const releaseYear = 2010;
const age = Math.max(0, new Date().getFullYear() - releaseYear);
const ageLabel = String(age);
const digits = [
  "M18 4C7 4 4 15 4 28S7 52 18 52S32 41 32 28S29 4 18 4Z",
  "M7 15L19 5V51M7 51H31",
  "M5 13C8 4 21 1 27 8C37 19 23 31 5 51H33",
  "M5 10C12 2 31 2 31 15C31 23 23 26 15 26C26 26 33 30 33 39C33 53 14 56 4 46",
  "M24 5L3 35H34M25 17V52",
  "M31 5H8L5 27C14 20 32 23 32 38C32 53 13 57 4 46",
  "M30 8C11 -4 4 16 4 31S10 52 19 52C35 52 36 28 21 26C14 25 8 29 5 35",
  "M3 5H33L13 52",
  "M18 4C2 4 1 22 18 27C37 32 36 52 18 52C0 52 1 32 18 27C35 22 34 4 18 4Z",
  "M5 48C24 61 32 41 32 25S26 4 17 4C1 4 0 28 15 30C22 31 28 27 31 21"
];

const drawing = document.querySelector("[data-printer-drawing]");
const ageDrawing = drawing.querySelector("[data-age-drawing]");
const digitGroup = drawing.querySelector("[data-age-digits]");
const unit = drawing.querySelector("[data-age-unit]");
const toggle = document.querySelector("[data-drawing-toggle]");
const digitStride = 42;
const unitOffset = ageLabel.length * digitStride + 10;
const svgNamespace = ageDrawing.namespaceURI;

document.querySelector("[data-printer-age]").textContent = ageLabel;
digitGroup.replaceChildren(...Array.from(ageLabel, (digit, index) => {
  const path = document.createElementNS(svgNamespace, "path");
  path.setAttribute("d", digits[Number(digit)]);
  path.setAttribute("pathLength", "1");
  path.setAttribute("transform", `translate(${index * digitStride})`);
  return path;
}));
ageDrawing.setAttribute("transform", `translate(${(640 - unitOffset - 143) / 2} 296)`);
unit.setAttribute("transform", `translate(${unitOffset})`);

drawing.dataset.animate = "";
toggle.hidden = false;
toggle.addEventListener("click", () => {
  const playing = drawing.toggleAttribute("data-animate");
  toggle.textContent = playing ? "Stop" : "Play";
  toggle.setAttribute("aria-label", playing ? "Stop printer animation" : "Play printer animation");
});
