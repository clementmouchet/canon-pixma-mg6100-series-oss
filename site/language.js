// Keep the current section when switching languages, including after an in-page jump.
function updateLanguageLinks() {
  for (const link of document.querySelectorAll("a[hreflang]")) {
    link.hash = location.hash;
  }
}

updateLanguageLinks();
window.addEventListener("hashchange", updateLanguageLinks);
