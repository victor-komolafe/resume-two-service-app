<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Victor Komolafe · Resume</title>
  @if ($aiConnectionString)
    {{-- Application Insights browser SDK: page views and failed API calls --}}
    <script src="https://js.monitor.azure.com/scripts/b/ai.3.gbl.min.js" crossorigin="anonymous"></script>
    <script>
      try {
        const ai = new Microsoft.ApplicationInsights.ApplicationInsights({
          config: { connectionString: @json($aiConnectionString), enableCorsCorrelation: true }
        });
        ai.loadAppInsights();
        ai.trackPageView();
      } catch (e) { console.warn("Application Insights not loaded", e); }
    </script>
  @endif
  <style>
    :root { --ink:#14213D; --muted:#4A5568; --accent:#1F5FBF; --bg:#F5F6F2; --card:#FCFCFA; --line:#D3D9E2; }
    * { box-sizing: border-box; }
    body { margin:0; font-family: system-ui, -apple-system, "Segoe UI", Roboto, sans-serif; background:var(--bg); color:var(--ink); line-height:1.5; }
    main { max-width: 860px; margin: 0 auto; padding: 48px 24px 64px; }
    header h1 { font-size: 2.6rem; margin: 0; letter-spacing: -0.02em; }
    header p.title { color: var(--accent); font-weight: 600; margin: 4px 0 12px; font-size: 1.15rem; }
    header p.summary { color: var(--muted); margin: 0; max-width: 640px; }
    h2 { font-size: 1rem; text-transform: uppercase; letter-spacing: 0.08em; color: var(--accent); margin: 40px 0 12px; }
    .card { background: var(--card); border: 1px solid var(--line); border-radius: 12px; padding: 16px 20px; margin-bottom: 12px; }
    .card strong { display: block; }
    .card span { color: var(--muted); }
    .skills { display: flex; flex-wrap: wrap; gap: 8px; }
    .skills span { background: #DCE8FA; color: #163F82; border-radius: 999px; padding: 4px 12px; font-size: 0.95rem; }
    footer { margin-top: 48px; font-size: 0.85rem; color: var(--muted); border-top: 1px solid var(--line); padding-top: 16px; }
    .error { color: #A84A15; }
  </style>
</head>
<body>
  <main id="app"><p>Loading profile…</p></main>

  <script>
    const API_URL = @json($apiUrl);
    const app = document.getElementById("app");
    const esc = s => String(s).replace(/[&<>"']/g, c => ({ "&":"&amp;", "<":"&lt;", ">":"&gt;", '"':"&quot;", "'":"&#39;" }[c]));

    fetch(`${API_URL}/api/profile`)
      .then(r => { if (!r.ok) throw new Error(`API returned ${r.status}`); return r.json(); })
      .then(p => {
        app.innerHTML = `
          <header>
            <h1>${esc(p.name)}</h1>
            <p class="title">${esc(p.title)}</p>
            <p class="summary">${esc(p.summary)}</p>
          </header>
          <h2>Education</h2>
          ${p.education.map(e => `<div class="card"><strong>${esc(e.degree)}</strong><span>${esc(e.school)}</span></div>`).join("")}
          <h2>Skills</h2>
          <div class="skills">${p.skills.map(s => `<span>${esc(s)}</span>`).join("")}</div>
          <h2>Projects</h2>
          ${p.projects.map(x => `<div class="card"><strong>${esc(x.name)}</strong><span>${esc(x.detail)}</span></div>`).join("")}
          <footer>Served by the <b>web</b> container (Laravel) · data from the <b>api</b> container at ${esc(API_URL)}</footer>`;
      })
      .catch(err => {
        app.innerHTML = `<p class="error">Could not load the profile from the API (${esc(err.message)}).</p>`;
      });
  </script>
</body>
</html>
