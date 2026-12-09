const express = require("express");
const db = require("../db");
const { requireAuth } = require("../middleware/auth");

const router = express.Router();

// ======================================
// CAMBIAR PRIVACIDAD DE MI CUENTA
// PATCH /api/users/me/privacy
// ======================================

router.patch("/me/privacy", requireAuth, async (req, res) => {
  try {
    const isPrivate = req.body.is_private;

    if (typeof isPrivate !== "boolean") {
      return res.status(400).json({
        error: "El valor de privacidad debe ser verdadero o falso."
      });
    }

    const result = await db.query(
      `UPDATE users
       SET is_private = $1
       WHERE id = $2
       RETURNING id, username, is_private`,
      [isPrivate, req.user.id]
    );

    if (!result.rowCount) {
      return res.status(404).json({
        error: "No se encontró tu cuenta."
      });
    }

    res.json({
      user: result.rows[0],
      message: isPrivate
        ? "Tu cuenta ahora es privada."
        : "Tu cuenta ahora es pública."
    });

  } catch (error) {
    console.error("Error cambiando privacidad:", error);
    res.status(500).json({
      error: "No se pudo cambiar la privacidad."
    });
  }
});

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
        u.cover_url,
        u.bio,
        u.is_private,
        u.created_at,
        u.last_seen_at,
        COALESCE(u.presence_status, 'disponible') AS presence_status,
        u.status_text,
        (u.last_seen_at IS NOT NULL AND u.last_seen_at > NOW() - INTERVAL '75 seconds') AS online,
        (CASE WHEN u.id = $2 THEN u.name_changed_at END) AS name_changed_at,
        (CASE WHEN u.id = $2 THEN u.username_changed_at END) AS username_changed_at,
        u.is_verified,
        (CASE WHEN u.plaque_enabled THEN u.active_plaque END) AS plaque,
        u.is_admin,
        u.lives_in,
        u.hometown,
        u.moved_from,
        u.relationship,
        u.studies,
        u.works_at,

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
          SELECT 1 FROM follows f
          WHERE f.follower_id = $2
          AND f.following_id = u.id
        ) AS is_following,

        EXISTS(
          SELECT 1 FROM follow_requests fr
          WHERE fr.requester_id = $2
          AND fr.target_id = u.id
          AND fr.status = 'pending'
        ) AS is_requested,

        (
          u.id = $2
          OR NOT u.is_private
          OR EXISTS(
            SELECT 1 FROM follows f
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
    console.error(error);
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
           SELECT 1 FROM follows f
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
    console.error(error);
    res.status(500).json({
      error: "No se pudieron cargar las publicaciones."
    });
  }
});

module.exports = router;
