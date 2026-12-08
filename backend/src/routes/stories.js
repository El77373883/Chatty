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

function duracionVideo(rutaArchivo) {
  return new Promise((resolve, reject) => {
    execFile(
      "ffprobe",
      [
        "-v", "error",
        "-show_entries", "format=duration",
        "-of", "default=noprint_wrappers=1:nokey=1",
        rutaArchivo
      ],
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

    const extension = path.extname(nombre).toLowerCase();

    if (EXTENSIONES_VIDEO.has(extension)) {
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
