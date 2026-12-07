
const express = require("express");
const db = require("../db");
const { requireAuth } = require("../middleware/auth");

const router = express.Router();

// Publicar una historia usando una URL de archivo ya subido
router.post("/", requireAuth, async (req, res) => {
  try {
    const { media_url } = req.body;

    if (
      typeof media_url !== "string" ||
      !media_url.startsWith("/uploads/")
    ) {
      return res.status(400).json({ error: "Archivo de historia no válido." });
    }

    const result = await db.query(
      `INSERT INTO stories (user_id, media_url)
       VALUES ($1, $2)
       RETURNING id, media_url, created_at, expires_at`,
      [req.user.id, media_url]
    );

    res.status(201).json({ story: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo crear la historia." });
  }
});

// Consultar historias vigentes
router.get("/", requireAuth, async (req, res) => {
  try {
    const result = await db.query(
      `SELECT s.id, s.media_url, s.created_at, s.expires_at,
              u.id AS user_id, u.username, u.display_name, u.avatar_url
       FROM stories s
       JOIN users u ON u.id = s.user_id
       WHERE s.expires_at > NOW()
       ORDER BY s.created_at DESC
       LIMIT 100`,
      []
    );

    res.json({ stories: result.rows });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudieron cargar las historias." });
  }
});

// Eliminar una historia propia
router.delete("/:id", requireAuth, async (req, res) => {
  try {
    const result = await db.query(
      "DELETE FROM stories WHERE id = $1 AND user_id = $2 RETURNING id",
      [req.params.id, req.user.id]
    );

    if (!result.rowCount) {
      return res.status(404).json({ error: "Historia no encontrada." });
    }

    res.json({ deleted: true });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo eliminar la historia." });
  }
});

module.exports = router;
