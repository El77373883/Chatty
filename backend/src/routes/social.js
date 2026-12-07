
const express = require("express");
const db = require("../db");
const { requireAuth } = require("../middleware/auth");

const router = express.Router();

// Seguir a un usuario
router.post("/users/:id/follow", requireAuth, async (req, res) => {
  try {
    const target = req.params.id;
    const me = req.user.id;

    if (target === me) {
      return res.status(400).json({ error: "No puedes seguirte a ti mismo." });
    }

    const user = await db.query("SELECT id FROM users WHERE id = $1", [target]);

    if (!user.rowCount) {
      return res.status(404).json({ error: "Usuario no encontrado." });
    }

    await db.query(
      `INSERT INTO follows (follower_id, following_id)
       VALUES ($1, $2)
       ON CONFLICT DO NOTHING`,
      [me, target]
    );

    await db.query(
      `INSERT INTO notifications (recipient_id, actor_id, type)
       VALUES ($1, $2, 'follow')`,
      [target, me]
    );

    res.json({ following: true });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo seguir al usuario." });
  }
});

// Dejar de seguir
router.delete("/users/:id/follow", requireAuth, async (req, res) => {
  try {
    await db.query(
      "DELETE FROM follows WHERE follower_id = $1 AND following_id = $2",
      [req.user.id, req.params.id]
    );

    res.json({ following: false });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo dejar de seguir." });
  }
});

// Dar like
router.post("/posts/:id/like", requireAuth, async (req, res) => {
  try {
    const post = await db.query(
      "SELECT id, user_id FROM posts WHERE id = $1",
      [req.params.id]
    );

    if (!post.rowCount) {
      return res.status(404).json({ error: "Publicación no encontrada." });
    }

    const result = await db.query(
      `INSERT INTO post_likes (user_id, post_id)
       VALUES ($1, $2)
       ON CONFLICT DO NOTHING
       RETURNING id`,
      [req.user.id, req.params.id]
    );

    if (result.rowCount && post.rows[0].user_id !== req.user.id) {
      await db.query(
        `INSERT INTO notifications (recipient_id, actor_id, type, post_id)
         VALUES ($1, $2, 'like', $3)`,
        [post.rows[0].user_id, req.user.id, req.params.id]
      );
    }

    res.json({ liked: true });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo dar me gusta." });
  }
});

// Quitar like
router.delete("/posts/:id/like", requireAuth, async (req, res) => {
  try {
    await db.query(
      "DELETE FROM post_likes WHERE user_id = $1 AND post_id = $2",
      [req.user.id, req.params.id]
    );

    res.json({ liked: false });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo quitar el me gusta." });
  }
});

// Comentar
router.post("/posts/:id/comments", requireAuth, async (req, res) => {
  try {
    const content = req.body.content;

    if (typeof content !== "string" || !content.trim() || content.length > 1000) {
      return res.status(400).json({ error: "Comentario no válido." });
    }

    const post = await db.query(
      "SELECT id, user_id FROM posts WHERE id = $1",
      [req.params.id]
    );

    if (!post.rowCount) {
      return res.status(404).json({ error: "Publicación no encontrada." });
    }

    const result = await db.query(
      `INSERT INTO comments (user_id, post_id, content)
       VALUES ($1, $2, $3)
       RETURNING id, content, created_at`,
      [req.user.id, req.params.id, content.trim()]
    );

    if (post.rows[0].user_id !== req.user.id) {
      await db.query(
        `INSERT INTO notifications (recipient_id, actor_id, type, post_id)
         VALUES ($1, $2, 'comment', $3)`,
        [post.rows[0].user_id, req.user.id, req.params.id]
      );
    }

    res.status(201).json({ comment: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo publicar el comentario." });
  }
});

// Ver comentarios
router.get("/posts/:id/comments", requireAuth, async (req, res) => {
  try {
    const result = await db.query(
      `SELECT c.id, c.content, c.created_at,
              u.id AS user_id, u.username, u.display_name, u.avatar_url
       FROM comments c
       JOIN users u ON u.id = c.user_id
       WHERE c.post_id = $1
       ORDER BY c.created_at ASC
       LIMIT 100`,
      [req.params.id]
    );

    res.json({ comments: result.rows });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudieron cargar los comentarios." });
  }
});

module.exports = router;
