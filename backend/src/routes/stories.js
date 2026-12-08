const express = require("express");
const path = require("path");
const fs = require("fs");
const { execFile } = require("child_process");
const db = require("../db");
const { requireAuth } = require("../middleware/auth");

const router = express.Router();

const uploadDir = process.env.UPLOAD_DIR || path.join(process.cwd(), "uploads");
const MAX_VIDEO_SEGUNDOS = 60;
const EXTENSIONES_VIDEO = new Set([".mp4", ".mov"]);

// Quién puede ver una historia ($1 = usuario que mira)
const PUEDE_VER = `
         u.id = $1
         OR (
           NOT EXISTS(
             SELECT 1 FROM story_people sp
             WHERE sp.owner_id = u.id AND sp.person_id = $1 AND sp.hidden
           )
           AND (
             s.audience = 'todos'
             OR (s.audience = 'amigos' AND EXISTS(
               SELECT 1 FROM story_people sp
               WHERE sp.owner_id = u.id AND sp.person_id = $1 AND sp.close_friend
             ))
           )
           AND (
             u.is_private = FALSE
             OR EXISTS(
               SELECT 1 FROM follows f
               WHERE f.follower_id = $1 AND f.following_id = u.id
             )
           )
         )`;

function duracionVideo(rutaArchivo) {
  return new Promise((resolve, reject) => {
    execFile(
      "ffprobe",
      ["-v", "error", "-show_entries", "format=duration",
       "-of", "default=noprint_wrappers=1:nokey=1", rutaArchivo],
      { timeout: 15000 },
      (error, stdout) => {
        if (error) return reject(error);
        const segundos = parseFloat(String(stdout).trim());
        if (!Number.isFinite(segundos)) {
          return reject(new Error("Duración no válida."));
        }
        resolve(segundos);
      }
    );
  });
}

// Publicar una historia usando un archivo ya subido
router.post("/", requireAuth, async (req, res) => {
  try {
    const { media_url } = req.body;

    if (typeof media_url !== "string" || !media_url.startsWith("/uploads/")) {
      return res.status(400).json({ error: "Archivo de historia no válido." });
    }

    const nombre = path.basename(media_url);
    const ruta = path.join(uploadDir, nombre);

    if (!fs.existsSync(ruta)) {
      return res.status(400).json({ error: "El archivo no existe." });
    }

    if (EXTENSIONES_VIDEO.has(path.extname(nombre).toLowerCase())) {
      let segundos;
      try {
        segundos = await duracionVideo(ruta);
      } catch (error) {
        console.error(error);
        return res.status(400).json({ error: "No se pudo leer el video." });
      }

      if (segundos > MAX_VIDEO_SEGUNDOS + 1) {
        fs.unlink(ruta, () => {});
        return res.status(400).json({
          error: "Los videos de historia pueden durar máximo 1 minuto."
        });
      }
    }

    const result = await db.query(
      `INSERT INTO stories (user_id, media_url)
       VALUES ($1, $2)
       RETURNING id, media_url, created_at, expires_at`,
      [req.user.id, `/uploads/${nombre}`]
    );

    res.status(201).json({ story: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo crear la historia." });
  }
});

// Historias vigentes que este usuario tiene permiso de ver
router.get("/", requireAuth, async (req, res) => {
  try {
    const result = await db.query(
      `SELECT s.id, s.media_url, s.created_at, s.expires_at, s.audience,
              u.id AS user_id, u.username, u.display_name, u.avatar_url
       FROM stories s
       JOIN users u ON u.id = s.user_id
       WHERE s.expires_at > NOW()
       AND (
${PUEDE_VER}
       )
       ORDER BY s.created_at DESC
       LIMIT 100`,
      [req.user.id]
    );

    res.json({ stories: result.rows });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudieron cargar las historias." });
  }
});

// Cambiar quién ve una historia propia: "todos" o "solo_yo"
router.patch("/:id", requireAuth, async (req, res) => {
  try {
    const { audience } = req.body;

    if (!["todos", "amigos", "solo_yo"].includes(audience)) {
      return res.status(400).json({ error: "Privacidad no válida." });
    }

    const result = await db.query(
      `UPDATE stories SET audience = $1
       WHERE id = $2 AND user_id = $3
       RETURNING id, audience`,
      [audience, req.params.id, req.user.id]
    );

    if (!result.rowCount) {
      return res.status(404).json({ error: "Historia no encontrada." });
    }

    res.json({ story: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo cambiar la privacidad." });
  }
});

// Mis seguidores, con su estado para historias
router.get("/personas", requireAuth, async (req, res) => {
  try {
    const result = await db.query(
      `SELECT u.id, u.username,
              COALESCE(sp.hidden, FALSE) AS hidden,
              COALESCE(sp.close_friend, FALSE) AS close_friend
       FROM follows f
       JOIN users u ON u.id = f.follower_id
       LEFT JOIN story_people sp ON sp.owner_id = $1 AND sp.person_id = u.id
       WHERE f.following_id = $1
       ORDER BY u.username`,
      [req.user.id]
    );
    res.json({ people: result.rows });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo cargar la lista." });
  }
});

router.put("/personas/:id", requireAuth, async (req, res) => {
  try {
    const { hidden, close_friend } = req.body;
    if (typeof hidden !== "boolean" || typeof close_friend !== "boolean") {
      return res.status(400).json({ error: "Datos no válidos." });
    }
    const result = await db.query(
      `INSERT INTO story_people (owner_id, person_id, hidden, close_friend)
       SELECT $1::uuid, follower_id, $3::boolean, $4::boolean FROM follows
       WHERE following_id = $1 AND follower_id = $2
       ON CONFLICT (owner_id, person_id)
       DO UPDATE SET hidden = $3, close_friend = $4`,
      [req.user.id, req.params.id, hidden, close_friend]
    );
    if (!result.rowCount) {
      return res.status(404).json({ error: "Seguidor no encontrado." });
    }
    res.json({ saved: true });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo guardar." });
  }
});

// Registrar que vi una historia
router.post("/:id/view", requireAuth, async (req, res) => {
  try {
    await db.query(
      `INSERT INTO story_views (story_id, viewer_id)
       SELECT s.id, $1::uuid FROM stories s
       JOIN users u ON u.id = s.user_id
       WHERE s.id = $2 AND s.expires_at > NOW() AND u.id <> $1
       AND (${PUEDE_VER})
       ON CONFLICT DO NOTHING`,
      [req.user.id, req.params.id]
    );
    res.json({ ok: true });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo registrar la vista." });
  }
});

// Reaccionar a una historia
router.post("/:id/reaction", requireAuth, async (req, res) => {
  try {
    const { reaction } = req.body;
    if (!["❤️", "😂", "😮", "😢", "🔥", "👍"].includes(reaction)) {
      return res.status(400).json({ error: "Reacción no válida." });
    }
    const result = await db.query(
      `INSERT INTO story_views (story_id, viewer_id, reaction)
       SELECT s.id, $1::uuid, $3::text FROM stories s
       JOIN users u ON u.id = s.user_id
       WHERE s.id = $2 AND s.expires_at > NOW() AND u.id <> $1
       AND (${PUEDE_VER})
       ON CONFLICT (story_id, viewer_id)
       DO UPDATE SET reaction = EXCLUDED.reaction`,
      [req.user.id, req.params.id, reaction]
    );
    if (!result.rowCount) {
      return res.status(404).json({ error: "Historia no encontrada." });
    }
    res.json({ ok: true });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo reaccionar." });
  }
});

// Quién vio mi historia (solo el dueño)
router.get("/:id/views", requireAuth, async (req, res) => {
  try {
    const result = await db.query(
      `SELECT u.id, u.username, u.avatar_url, v.viewed_at, v.reaction
       FROM story_views v
       JOIN stories s ON s.id = v.story_id
       JOIN users u ON u.id = v.viewer_id
       WHERE s.id = $1 AND s.user_id = $2
       ORDER BY v.viewed_at DESC`,
      [req.params.id, req.user.id]
    );
    res.json({ views: result.rows });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudieron cargar las vistas." });
  }
});

// Eliminar una historia propia
router.delete("/:id", requireAuth, async (req, res) => {
  try {
    const result = await db.query(
      "DELETE FROM stories WHERE id = $1 AND user_id = $2 RETURNING id, media_url",
      [req.params.id, req.user.id]
    );

    if (!result.rowCount) {
      return res.status(404).json({ error: "Historia no encontrada." });
    }

    const archivo = path.join(uploadDir, path.basename(result.rows[0].media_url));
    fs.unlink(archivo, () => {});

    res.json({ deleted: true });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: "No se pudo eliminar la historia." });
  }
});

module.exports = router;
