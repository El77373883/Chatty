const express = require("express");
const db = require("../db");
const { requireAuth } = require("../middleware/auth");

const router = express.Router();

const DOMINIO = "https://77-216-189-173.sslip.io";

function normalizarUrl(valor) {
  if (typeof valor !== "string") return null;
  const limpio = valor.startsWith(DOMINIO) ? valor.slice(DOMINIO.length) : valor;
  return limpio.startsWith("/uploads/") ? limpio : null;
}

async function guardarPerfil(req, res) {
  try {
    const b = req.body || {};
    console.log("Guardar perfil:", req.method, JSON.stringify(b));

    const campos = [];
    const valores = [];
    const agregar = (columna, valor) => {
      valores.push(valor);
      campos.push(`${columna} = $${valores.length}`);
    };

    if (typeof b.display_name === "string") {
      const nombre = b.display_name.trim();
      if (nombre.length < 2 || nombre.length > 60) {
        return res.status(400).json({ error: "El nombre debe tener entre 2 y 60 caracteres." });
      }
      agregar("display_name", nombre);
    }

    if (typeof b.bio === "string") {
      const bio = b.bio.trim();
      if (bio.length > 160) {
        return res.status(400).json({ error: "La biografía admite máximo 160 caracteres." });
      }
      agregar("bio", bio);
    }

    for (const columna of ["avatar_url", "cover_url"]) {
      if (b[columna] === null) {
        agregar(columna, null);
      } else if (b[columna] !== undefined) {
        const url = normalizarUrl(b[columna]);
        if (!url) {
          return res.status(400).json({ error: "Archivo no válido." });
        }
        agregar(columna, url);
      }
    }

    if (!campos.length) {
      return res.status(400).json({ error: "No hay cambios para guardar." });
    }

    valores.push(req.user.id);

    const result = await db.query(
      `UPDATE users SET ${campos.join(", ")}
       WHERE id = $${valores.length}
       RETURNING id, display_name, username, email, avatar_url, cover_url, bio`,
      valores
    );

    res.json({ user: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo guardar el perfil." });
  }
}

router.patch("/me", requireAuth, guardarPerfil);
router.put("/me", requireAuth, guardarPerfil);

module.exports = router;
