const express = require("express");
const db = require("../db");
const { requireAuth } = require("../middleware/auth");

const router = express.Router();

// ======================================
// CONSULTAR PERFIL
// ======================================

router.get("/:username", requireAuth, async (req, res) => {
  try {
    const username = req.params.username.toLowerCase();
    const me = req.user.id;

    const result = await db.query(
      `SELECT
        u.id,
        u.display_name,
        u.username,
        u.avatar_url,
        u.bio,
        u.is_private,

        (SELECT COUNT(*)
         FROM posts p
         WHERE p.user_id = u.id) AS posts_count,

        (SELECT COUNT(*)
         FROM follows f
         WHERE f.following_id = u.id) AS followers_count,

        (SELECT COUNT(*)
         FROM follows f
         WHERE f.follower_id = u.id) AS following_count,

        EXISTS(
          SELECT 1
          FROM follows f
          WHERE f.follower_id = $2
          AND f.following_id = u.id
        ) AS is_following,

        EXISTS(
          SELECT 1
          FROM follow_requests fr
          WHERE fr.requester_id = $2
          AND fr.target_id = u.id
          AND fr.status = 'pending'
        ) AS is_requested,

        (
          u.id = $2
          OR NOT u.is_private
          OR EXISTS(
            SELECT 1
            FROM follows f
            WHERE f.follower_id = $2
            AND f.following_id = u.id
          )
        ) AS can_view_posts

       FROM users u
       WHERE u.username = $1`,
      [username, me]
    );

    if (!result.rowCount) {
      return res.status(404).json({
        error: "Perfil no encontrado."
      });
    }

    res.json({
      user: result.rows[0]
    });

  } catch (error) {
    console.error("Error al consultar perfil:", error);

    res.status(500).json({
      error: "No se pudo cargar el perfil."
    });
  }
});

// ======================================
// PUBLICACIONES DE UN PERFIL
// ======================================

router.get("/:username/posts", requireAuth, async (req, res) => {
  try {
    const username = req.params.username.toLowerCase();
    const me = req.user.id;

    const result = await db.query(
      `SELECT
        p.id,
        p.caption,
        p.media_url,
        p.created_at,
        u.id AS user_id,
        u.display_name,
        u.username

       FROM posts p

       JOIN users u ON u.id = p.user_id

       WHERE u.username = $1

       AND (
         u.id = $2
         OR u.is_private = FALSE
         OR EXISTS(
           SELECT 1
           FROM follows f
           WHERE f.follower_id = $2
           AND f.following_id = u.id
         )
       )

       ORDER BY p.created_at DESC
       LIMIT 50`,
      [username, me]
    );

    res.json({
      posts: result.rows
    });

  } catch (error) {
    console.error("Error al cargar publicaciones:", error);

    res.status(500).json({
      error: "No se pudieron cargar las publicaciones."
    });
  }
});

module.exports = router;
