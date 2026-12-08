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

router.patch("/", requireAuth, async (req, res) => {
  try {
    const { display_name, bio, avatar_url, cover_url } = req.body || {};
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
      agregar("display_name", nombre);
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
      return res.status(400).json({ error: "No hay cambios para guardar." });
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
    console.error(error);
    res.status(500).json({ error: "No se pudo guardar el perfil." });
  }
});

module.exports = router;
