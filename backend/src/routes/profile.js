const express = require("express");
const db = require("../db");
const { requireAuth } = require("../middleware/auth");

const path = require("path");
const fs = require("fs");
const { execFile } = require("child_process");

const router = express.Router();

const uploadDir = process.env.UPLOAD_DIR || path.join(process.cwd(), "uploads");

// Reduce un GIF (tamaño, cuadros por segundo y colores) para que cargue rápido.
// Reemplaza el archivo con el mismo nombre; si algo falla, deja el original.
function optimizarGif(url, ancho, fps) {
  return new Promise((resolve) => {
    if (typeof url !== "string" || !url.endsWith(".gif")) return resolve();

    const original = path.join(uploadDir, path.basename(url));
    const temporal = original.replace(/\.gif$/, "-opt.gif");
    const filtro =
      `fps=${fps},scale='min(${ancho},iw)':-2:flags=lanczos,split[a][b];` +
      `[a]palettegen=max_colors=128[p];[b][p]paletteuse=dither=bayer:bayer_scale=3`;

    execFile(
      "ffmpeg",
      ["-y", "-v", "error", "-i", original, "-vf", filtro, "-loop", "0", temporal],
      { timeout: 45000 },
      (error) => {
        if (error) {
          fs.unlink(temporal, () => {});
          return resolve();
        }
        try {
          if (fs.statSync(temporal).size < fs.statSync(original).size) {
            fs.renameSync(temporal, original);
          } else {
            fs.unlinkSync(temporal);
          }
        } catch (e) {
          fs.unlink(temporal, () => {});
        }
        resolve();
      }
    );
  });
}

const URL_VALIDA = /^\/uploads\/[\w-]+\.(jpg|jpeg|png|gif|webp)$/;
const PORTADA_VALIDA = /^\/uploads\/[\w-]+\.(jpg|jpeg|png|gif|webp|mp4)$/;

const DIAS_ESPERA = 30;
const MS_DIA = 24 * 60 * 60 * 1000;

// Días que faltan para poder cambiar de nuevo (0 = ya se puede)
function diasRestantes(fecha) {
  if (!fecha) return 0;
  const faltan = DIAS_ESPERA * MS_DIA - (Date.now() - new Date(fecha).getTime());
  return faltan > 0 ? Math.ceil(faltan / MS_DIA) : 0;
}

router.patch("/", requireAuth, async (req, res) => {
  try {
    const { display_name, bio, avatar_url, cover_url, username } = req.body || {};

    const actual = await db.query(
      `SELECT display_name, username, name_changed_at, username_changed_at
       FROM users WHERE id = $1`,
      [req.user.id]
    );
    if (!actual.rowCount) {
      return res.status(404).json({ error: "Cuenta no encontrada." });
    }
    const yo = actual.rows[0];
    const CAMPOS_EXTRA = ["lives_in", "hometown", "moved_from", "relationship", "studies", "works_at"];

    const campos = [];
    const valores = [];
    const agregar = (columna, valor) => {
      valores.push(valor);
      campos.push(`${columna} = $${valores.length}`);
    };

    if (display_name !== undefined) {
      const nombre = typeof display_name === "string" ? display_name.trim() : "";
      if (!nombre || nombre.length > 60) {
        return res.status(400).json({ error: "Revisa el nombre." });
      }
      // Solo cuenta como cambio si el nombre es distinto al actual
      if (nombre !== yo.display_name) {
        const faltan = diasRestantes(yo.name_changed_at);
        if (faltan > 0) {
          return res.status(429).json({
            error: `Podrás cambiar tu nombre en ${faltan} día${faltan === 1 ? "" : "s"}.`
          });
        }
        agregar("display_name", nombre);
        campos.push("name_changed_at = NOW()");
      }
    }

    if (username !== undefined) {
      const nuevo = typeof username === "string" ? username.trim().toLowerCase().replace(/^@/, "") : "";
      if (!/^[a-z0-9_.]{3,24}$/.test(nuevo)) {
        return res.status(400).json({
          error: "El usuario debe tener de 3 a 24 caracteres: letras, números, _ o ."
        });
      }
      if (nuevo !== yo.username) {
        const faltan = diasRestantes(yo.username_changed_at);
        if (faltan > 0) {
          return res.status(429).json({
            error: `Podrás cambiar tu usuario en ${faltan} día${faltan === 1 ? "" : "s"}.`
          });
        }
        const ocupado = await db.query(
          "SELECT 1 FROM users WHERE username = $1 AND id <> $2",
          [nuevo, req.user.id]
        );
        if (ocupado.rowCount) {
          return res.status(409).json({ error: "Ese usuario ya está ocupado." });
        }
        agregar("username", nuevo);
        campos.push("username_changed_at = NOW()");
      }
    }

    if (bio !== undefined) {
      if (typeof bio !== "string" || bio.length > 160) {
        return res.status(400).json({ error: "Revisa la biografía." });
      }
      agregar("bio", bio.trim());
    }

    for (const campo of CAMPOS_EXTRA) {
      const v = (req.body || {})[campo];
      if (v === undefined) continue;
      if (typeof v !== "string" || v.length > 80) {
        return res.status(400).json({ error: "Revisa tus datos personales." });
      }
      agregar(campo, v.trim() === "" ? null : v.trim());
    }

    if (avatar_url != null) {
      if (typeof avatar_url !== "string" || !URL_VALIDA.test(avatar_url)) {
        return res.status(400).json({ error: "Foto no válida." });
      }
      agregar("avatar_url", avatar_url);
    }

    if (cover_url != null) {
      if (typeof cover_url !== "string" || !PORTADA_VALIDA.test(cover_url)) {
        return res.status(400).json({ error: "Portada no válida." });
      }
      agregar("cover_url", cover_url);
    }

    if (!campos.length) {
      // Nada distinto que guardar (por ejemplo, mismo nombre y mismo usuario)
      return res.json({ saved: true, unchanged: true });
    }

    // Optimizar los GIF nuevos antes de guardarlos
    await optimizarGif(avatar_url, 400, 12);
    await optimizarGif(cover_url, 720, 15);

    valores.push(req.user.id);

    await db.query(
      `UPDATE users SET ${campos.join(", ")} WHERE id = $${valores.length}`,
      valores
    );

    res.json({ saved: true });
  } catch (error) {
    if (error && error.code === "23505") {
      return res.status(409).json({ error: "Ese usuario ya está ocupado." });
    }
    console.error(error);
    res.status(500).json({ error: "No se pudo guardar el perfil." });
  }
});

module.exports = router;
