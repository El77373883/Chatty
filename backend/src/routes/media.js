
const express = require("express");
const multer = require("multer");
const path = require("path");
const fs = require("fs");
const crypto = require("crypto");
const { requireAuth } = require("../middleware/auth");

const router = express.Router();

const uploadDir = process.env.UPLOAD_DIR || path.join(process.cwd(), "uploads");
fs.mkdirSync(uploadDir, { recursive: true });

const tiposPermitidos = new Set([
  "image/jpeg",
  "image/gif",
  "image/png",
  "image/webp",
  "image/heic",
  "video/mp4",
  "video/quicktime"
]);

// Documentos permitidos por extensión (nada de html, svg ni scripts)
const extensionesDocumento = new Set([
  ".pdf", ".txt", ".csv", ".zip", ".doc", ".docx",
  ".xls", ".xlsx", ".ppt", ".pptx", ".mp3", ".m4a"
]);

const storage = multer.diskStorage({
  destination: (req, file, callback) => callback(null, uploadDir),

  filename: (req, file, callback) => {
    const extension = path.extname(file.originalname).toLowerCase();
    callback(null, `${crypto.randomUUID()}${extension}`);
  }
});

const upload = multer({
  storage,
  limits: {
    fileSize: 100 * 1024 * 1024,
    files: 1
  },
  fileFilter: (req, file, callback) => {
    const extension = path.extname(file.originalname).toLowerCase();

    if (!tiposPermitidos.has(file.mimetype) && !extensionesDocumento.has(extension)) {
      return callback(new Error("Tipo de archivo no permitido."));
    }

    callback(null, true);
  }
});

router.post("/", requireAuth, (req, res) => {
  upload.single("file")(req, res, (error) => {
    if (error) {
      return res.status(400).json({ error: error.message });
    }

    if (!req.file) {
      return res.status(400).json({ error: "Selecciona un archivo." });
    }

    return res.status(201).json({
      filename: req.file.filename,
      url: `/uploads/${req.file.filename}`,
      size: req.file.size,
      mimetype: req.file.mimetype
    });
  });
});

module.exports = router;
