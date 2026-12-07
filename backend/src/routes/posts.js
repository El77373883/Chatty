
const express = require("express");
const db = require("../db");
const { requireAuth } = require("../middleware/auth");

const router = express.Router();

router.get("/", requireAuth, async (req, res) => {
  try {
    const resultado = await db.query(
      `SELECT
         posts.id,
         posts.caption,
         posts.media_url,
         posts.created_at,
         users.display_name,
         users.username
       FROM posts
       INNER JOIN users ON users.id = posts.user_id
       ORDER BY posts.created_at DESC
       LIMIT 50`
    );

    return res.json({ posts: resultado.rows });
  } catch (error) {
    console.error("Error cargando publicaciones:", error);
    return res.status(500).json({ error: "No se pudieron cargar las publicaciones." });
  }
});

router.post("/", requireAuth, async (req, res) => {
  try {
    const { caption, media_url = null } = req.body;

    if (typeof caption !== "string" || caption.trim().length === 0) {
      return res.status(400).json({ error: "La publicación no puede estar vacía." });
    }

    if (caption.length > 2200) {
      return res.status(400).json({ error: "La publicación supera los 2200 caracteres." });
    }

    const resultado = await db.query(
      `INSERT INTO posts (user_id, caption, media_url)
       VALUES ($1, $2, $3)
       RETURNING id, caption, media_url, created_at`,
      [req.user.id, caption.trim(), media_url]
    );

    const post = resultado.rows[0];

    const autor = await db.query(
      "SELECT display_name, username FROM users WHERE id = $1",
      [req.user.id]
    );

    return res.status(201).json({
      ...post,
      display_name: autor.rows[0].display_name,
      username: autor.rows[0].username
    });
  } catch (error) {
    console.error("Error creando publicación:", error);
    return res.status(500).json({ error: "No se pudo crear la publicación." });
  }
});

module.exports = router;
