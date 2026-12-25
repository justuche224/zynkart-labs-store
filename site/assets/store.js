// The "Copy link" button on the install pages
document.getElementById('copy')?.addEventListener('click', async (e) => {
  const text = document.getElementById('repo').textContent;
  try { await navigator.clipboard.writeText(text); e.target.textContent = 'Copied'; }
  catch { e.target.textContent = 'Select the link below'; }
});
