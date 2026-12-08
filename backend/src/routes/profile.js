const express = require("express");
const db = require("../db");
const { requireAuth } = require("../middleware/auth");

const router = express.Router();

const URL_VALIDA = /^\/uploads\/[\w-]+\.(jpg|jpeg|png|gif|webp)$/;
const PORTADA_VALIDA = /^\/uploads\/[\w-]+\.(jpg|jpeg|png|gif|webp|mp4)$/;

router.patch("/", requireAuth, async (req, res) => {
  try {
    const { display_name, bio, avatar_url, cover_url } = req.body || {};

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
