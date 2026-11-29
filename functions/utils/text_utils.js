// Normalizes text to lowercase with no diacritics
function normalize(text) {
  return text.normalize("NFD").replace(/\p{Diacritic}/gu, "").toLowerCase();
}

module.exports = {
  normalize
};
