const express = require('express');
const path = require('path');
const app = express();
const PORT = Number(process.env.PORT || 3000);
const BACKEND_URL = process.env.BACKEND_URL || 'http://127.0.0.1:5000';
const workshops = [
  ['linux', 'Linux Basics'],
  ['python', 'Python & Bash'],
  ['flask', 'Flask & MongoDB'],
  ['docker', 'Docker']
];
const escape = value => String(value ?? '').replace(/[&<>"']/g, c =>
  ({'&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;'}[c]));
app.use(express.urlencoded({ extended: false, limit: '10kb' }));
app.use('/static', express.static(path.join(__dirname, 'public')));
function page(title, body) {
  return `<!DOCTYPE html><html lang="en"><head>
<meta charset="UTF-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>${escape(title)} | Workshop</title><link rel="stylesheet" href="/static/style.css">
</head><body><main class="layout"><section class="intro"><span class="brand">workshop<span class="dot">.</span></span>
<h1>Build skills.<br>One session at a time.</h1><p>Hands-on DevOps workshops covering the tools used in real projects.</p>
<div class="topics"><span>Linux</span><span>Python</span><span>Flask</span><span>Docker</span></div></section>
<section class="panel">${body}</section></main></body></html>`;
}
function form(values = {}, error = '') {
  const options = workshops.map(([id, name]) => `<option value="${id}"${values.workshop === id ? ' selected' : ''}>${escape(name)}</option>`).join('');
  return page('Register', `<h2>Join a workshop</h2><p class="muted">Enter your details to register.</p>
${error ? `<p class="error" role="alert">${escape(error)}</p>` : ''}
<form method="post" action="/register">
<label for="name">Full name</label>
<input id="name" name="name" value="${escape(values.name)}" placeholder="Enter your name" maxlength="80" required>
<label for="email">Email address</label>
<input id="email" name="email" type="email" value="${escape(values.email)}" placeholder="name@example.com" maxlength="254" required>
<label for="workshop">Workshop</label><select id="workshop" name="workshop" required>
<option value="">Choose a session</option>${options}</select>
<button type="submit">Register for workshop <span>→</span></button></form>`);
}
app.get('/', (req, res) => res.send(form()));
app.get('/health', (req, res) => res.json({status: 'ok', service: 'frontend'}));
app.get('/api', async (req, res) => {
  try {
    const response = await fetch(`${BACKEND_URL}/api`, {signal: AbortSignal.timeout(5000)});
    res.status(response.status).json(await response.json());
  } catch {
    res.status(502).json({error: 'Backend unavailable'});
  }
});
app.post('/register', async (req, res) => {
  const values = Object.fromEntries(['name','email','workshop'].map(k=>[k, typeof req.body[k] === 'string' ? req.body[k] : '']));
  try {
    const response = await fetch(`${BACKEND_URL}/submit`, {
      method: 'POST', headers: {'Content-Type': 'application/json'},
      body: JSON.stringify(values), signal: AbortSignal.timeout(5000)
    });
    const data = await response.json();
    if (!response.ok) return res.status(response.status).send(form(values, data.error || 'Submission failed'));
    return res.redirect(303, '/success');
  } catch {
    return res.status(502).send(form(values, 'Backend unavailable. Please try again.'));
  }
});
app.get('/success', (req, res) => res.send(page('Success', `<span class="check">✓</span><h2>Data submitted successfully</h2><p class="muted">Your workshop registration has been saved.</p><a class="button" href="/">Register another participant</a>`)));
app.listen(PORT, '0.0.0.0', () => console.log(`Express frontend listening on port ${PORT}; backend: ${BACKEND_URL}`));
