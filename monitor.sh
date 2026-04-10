#!/bin/bash

# Hentikan script jika ada error
set -e

echo "=========================================="
echo "🚀 Memulai Setup VPS Monitor (Ubuntu 24)"
echo "=========================================="

# 1. Update sistem & install prasyarat
echo "-> Update sistem dan install prasyarat..."
sudo apt update -y
sudo apt install -y curl ca-certificates gnupg

# 2. Install Node.js (LTS versi 20) via metode Keyring (Standar Ubuntu 24)
echo "-> Menyiapkan repository Node.js 20 LTS..."
sudo mkdir -p /etc/apt/keyrings
sudo rm -f /etc/apt/keyrings/nodesource.gpg # Hapus jika file sudah ada
curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key | sudo gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg
echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_20.x nodistro main" | sudo tee /etc/apt/sources.list.d/nodesource.list

echo "-> Install Node.js..."
sudo apt update -y
sudo apt install -y nodejs

# 3. Install PM2 secara Global
echo "-> Install PM2..."
sudo npm install pm2@latest -g

# 4. Setup direktori project
PROJECT_DIR="$HOME/vps-monitor"
echo "-> Setup direktori di $PROJECT_DIR..."
mkdir -p "$PROJECT_DIR"
cd "$PROJECT_DIR"

# Inisialisasi npm dan install dependencies
echo "-> Install package Express & Systeminformation..."
npm init -y >/dev/null
npm install express systeminformation >/dev/null

# 5. Buat file monitor.js
echo "-> Menulis script monitor.js..."
cat <<'EOF' >monitor.js
const express = require('express');
const si = require('systeminformation');

const app = express();
const PORT = 7123;

app.get('/api/metrics', async (req, res) => {
    try {
        const cpuLoad = await si.currentLoad();
        const graphics = await si.graphics();
        
        const gpuControllers = graphics.controllers.map(gpu => ({
            vendor: gpu.vendor,
            model: gpu.model,
            vram: gpu.vram,
            usage: gpu.utilizationGpu || 'N/A'
        }));

        res.json({
            cpu_usage_percent: cpuLoad.currentLoad.toFixed(2),
            gpu_info: gpuControllers
        });
    } catch (error) {
        res.status(500).json({ error: 'Gagal mengambil metrik' });
    }
});

app.listen(PORT, () => {
    console.log(`VPS Monitor berjalan di port ${PORT}`);
});
EOF

# 6. Start aplikasi dengan PM2
echo "-> Menjalankan service dengan PM2..."
pm2 delete vps-monitor 2>/dev/null || true
pm2 start monitor.js --name "vps-monitor"

# 7. Setup PM2 Auto Run saat Booting
echo "-> Konfigurasi PM2 Auto-Start saat booting..."
sudo env PATH=$PATH:/usr/bin $(which pm2) startup systemd -u $USER --hp $HOME
pm2 save

echo "=========================================="
echo "✅ Setup Selesai!"
echo "=========================================="
echo "Cek status: pm2 status"
echo "Cek log: pm2 logs vps-monitor"
echo ""
echo "Endpoint API kamu sudah aktif di port 7123."
echo "Jangan lupa buka port di UFW (Firewall default Ubuntu):"
echo "sudo ufw allow 7123/tcp"
