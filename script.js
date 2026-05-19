const languageToggle = document.getElementById('toggleLang');
let isEnglish = true;

function updateLanguage() {
  document.querySelectorAll('[data-lang-en]').forEach((element) => {
    const en = element.getAttribute('data-lang-en');
    const sw = element.getAttribute('data-lang-sw');
    element.textContent = isEnglish ? en : sw;
  });
}

languageToggle.addEventListener('click', () => {
  isEnglish = !isEnglish;
  updateLanguage();
  languageToggle.textContent = isEnglish ? 'Swahili / English' : 'English / Swahili';
});

updateLanguage();
