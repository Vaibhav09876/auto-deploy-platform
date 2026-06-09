'use strict';

const http = require('http');

const port = process.env.PORT || 3000;
const appName = process.env.APP_NAME || 'deployment-platform';
// BACKEND_URL is injected by Terraform as the internal Container Apps DNS name
const backendUrl = process.env.BACKEND_URL || 'http://localhost:4000';

// ---------------------------------------------------------------------------
// Helper: fetch JSON from the backend API using the built-in http module.
// No external dependencies needed — keeps the frontend image lean.
// ---------------------------------------------------------------------------
function fetchJson(url) {
  return new Promise((resolve, reject) => {
    http
      .get(url, (res) => {
        let raw = '';
        res.on('data', (chunk) => { raw += chunk; });
        res.on('end', () => {
          try {
            resolve(JSON.parse(raw));
          } catch (e) {
            reject(new Error(`JSON parse error from ${url}: ${e.message}`));
          }
        });
      })
      .on('error', reject);
  });
}

// ---------------------------------------------------------------------------
// HTML builder — receives live data from the backend and returns a full page.
// ---------------------------------------------------------------------------
function buildHtml(features, stats) {
  const featureCards = features
    .map(
      (f) => `
        <div class="card">
          <h3>${f.icon} ${f.title}</h3>
          <p>${f.description}</p>
        </div>`
    )
    .join('');

  return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Xoriant Deployment Platform</title>
  <style>
    :root {
      --primary: #002B5C;
      --accent:  #FF6600;
      --bg:      #F4F7F6;
      --text:    #333333;
      --white:   #FFFFFF;
    }
    body { margin:0; padding:0; font-family:'Segoe UI',Tahoma,Geneva,Verdana,sans-serif; background-color:var(--bg); color:var(--text); display:flex; flex-direction:column; min-height:100vh; }
    header { background-color:var(--primary); color:var(--white); padding:20px 40px; display:flex; justify-content:space-between; align-items:center; box-shadow:0 4px 6px rgba(0,0,0,0.1); }
    .logo  { font-size:24px; font-weight:800; letter-spacing:2px; color:var(--white); }
    .logo span { color:var(--accent); }
    .badge { background-color:#28a745; color:white; padding:8px 16px; border-radius:20px; font-size:14px; font-weight:bold; display:flex; align-items:center; gap:8px; }
    .badge::before { content:''; display:inline-block; width:10px; height:10px; background:white; border-radius:50%; animation:pulse 2s infinite; }
    @keyframes pulse { 0%,100%{transform:scale(0.95);opacity:1} 50%{transform:scale(1.2);opacity:0.7} }
    main { flex:1; padding:40px; max-width:1200px; margin:0 auto; width:100%; box-sizing:border-box; }
    .hero { text-align:center; margin-bottom:40px; }
    h1 { color:var(--primary); font-size:2.5rem; margin-bottom:10px; }
    .subtitle { font-size:1.2rem; color:#666; }
    .app-name { display:inline-block; background-color:var(--accent); color:white; padding:5px 15px; border-radius:15px; font-size:0.9rem; font-weight:bold; margin-top:10px; }
    /* Stats bar — data comes from /api/stats */
    .stats-bar { display:grid; grid-template-columns:repeat(auto-fit,minmax(180px,1fr)); gap:20px; margin-bottom:40px; }
    .stat { background:var(--primary); color:var(--white); padding:20px; border-radius:10px; text-align:center; }
    .stat-value { font-size:2rem; font-weight:800; color:var(--accent); }
    .stat-label { font-size:0.85rem; margin-top:5px; opacity:0.8; }
    /* Feature cards — data comes from /api/features */
    .grid { display:grid; grid-template-columns:repeat(auto-fit,minmax(250px,1fr)); gap:30px; }
    .card { background:var(--white); padding:30px; border-radius:10px; box-shadow:0 4px 15px rgba(0,0,0,0.05); border-top:4px solid var(--accent); transition:transform 0.3s; }
    .card:hover { transform:translateY(-5px); }
    .card h3 { color:var(--primary); margin-top:0; }
    .card p  { color:#555; line-height:1.6; margin-bottom:0; }
    footer { background-color:var(--primary); color:rgba(255,255,255,0.7); text-align:center; padding:20px; font-size:0.9rem; margin-top:auto; }
    @media(max-width:768px){ header{flex-direction:column;gap:20px;text-align:center} main{padding:20px} h1{font-size:2rem} }
  </style>
</head>
<body>
  <header>
    <div class="logo">XORIANT<span>.</span></div>
    <div class="badge">Platform Status: Live</div>
  </header>

  <main>
    <div class="hero">
      <h1>Self-Service Deployment Platform</h1>
      <div class="subtitle">Powered by Azure Container Apps</div>
      <div class="app-name">App: ${appName}</div>
    </div>

    <!-- Stats bar — populated from backend /api/stats -->
    <div class="stats-bar">
      <div class="stat">
        <div class="stat-value">${stats.deployments_total}</div>
        <div class="stat-label">Total Deployments</div>
      </div>
      <div class="stat">
        <div class="stat-value">${stats.active_deployments}</div>
        <div class="stat-label">Active Deployments</div>
      </div>
      <div class="stat">
        <div class="stat-value">${stats.uptime_percent}%</div>
        <div class="stat-label">Platform Uptime</div>
      </div>
      <div class="stat">
        <div class="stat-value">${stats.avg_deploy_time_seconds}s</div>
        <div class="stat-label">Avg Deploy Time</div>
      </div>
    </div>

    <!-- Feature cards — populated from backend /api/features -->
    <div class="grid">${featureCards}</div>
  </main>

  <footer>&copy; 2026 Xoriant Solutions. All rights reserved.</footer>
</body>
</html>`;
}

// ---------------------------------------------------------------------------
// HTTP server — on every request, fetch data from the backend then render.
// ---------------------------------------------------------------------------
const server = http.createServer(async (req, res) => {
  // Health check — required by Azure Container Apps
  if (req.url === '/health') {
    res.writeHead(200, { 'Content-Type': 'text/plain' });
    return res.end('OK');
  }

  try {
    // Parallel fetch: features and stats in a single round-trip budget
    const [featuresRes, statsRes] = await Promise.all([
      fetchJson(`${backendUrl}/api/features`),
      fetchJson(`${backendUrl}/api/stats`),
    ]);

    const html = buildHtml(featuresRes.data, statsRes.data);
    res.writeHead(200, { 'Content-Type': 'text/html' });
    res.end(html);
  } catch (err) {
    console.error('Backend fetch error:', err.message);
    res.writeHead(502, { 'Content-Type': 'text/plain' });
    res.end('Failed to load platform data from backend. Please try again.');
  }
});

server.listen(port, () => {
  console.log(`Frontend server running on port ${port} — backend: ${backendUrl}`);
});
