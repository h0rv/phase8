const choices = document.querySelectorAll('.choices a');
function markLanguage() {
  const selected = [...choices].find(link => link.hash === location.hash) ?? document.querySelector('.choices a[href="#lua"]');
  for (const link of choices) {
    if (link === selected) link.setAttribute('aria-current', 'true');
    else link.removeAttribute('aria-current');
  }
}
window.addEventListener('hashchange', markLanguage);
markLanguage();
