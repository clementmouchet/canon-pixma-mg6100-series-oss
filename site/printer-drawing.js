const releaseYear = 2010;
const age = Math.max(0, new Date().getFullYear() - releaseYear);
const ageLabel = String(age);
const digits = [
  ["M18 4C7 4 4 15 4 28S7 52 18 52S32 41 32 28S29 4 18 4Z"],
  ["M7 15L19 5V51", "M7 51H31"],
  ["M5 13C8 4 21 1 27 8C37 19 23 31 5 51H33"],
  ["M5 10C12 2 31 2 31 15C31 23 23 26 15 26C26 26 33 30 33 39C33 53 14 56 4 46"],
  ["M24 5L3 35H34", "M25 17V52"],
  ["M31 5H8L5 27C14 20 32 23 32 38C32 53 13 57 4 46"],
  ["M30 8C11 -4 4 16 4 31S10 52 19 52C35 52 36 28 21 26C14 25 8 29 5 35"],
  ["M3 5H33L13 52"],
  ["M18 4C2 4 1 22 18 27C37 32 36 52 18 52C0 52 1 32 18 27C35 22 34 4 18 4Z"],
  ["M31 21C28 27 22 31 15 30C0 28 1 4 17 4S32 13 32 25S24 61 5 48"]
];

const drawing = document.querySelector("[data-printer-drawing]");
const artwork = drawing.querySelector("svg");
const panel = drawing.closest(".showcase-panel");
const ageDrawing = drawing.querySelector("[data-age-drawing]");
const digitGroup = drawing.querySelector("[data-age-digits]");
const unit = drawing.querySelector("[data-age-unit]");
const toggle = document.querySelector("[data-drawing-toggle]");
const digitStride = 42;
const unitOffset = ageLabel.length * digitStride + 10;
const svgNamespace = ageDrawing.namespaceURI;
const reducedMotion = matchMedia("(prefers-reduced-motion: reduce)");

document.querySelector("[data-printer-age]").textContent = ageLabel;
digitGroup.replaceChildren(...[...ageLabel].flatMap((digit, index) => digits[Number(digit)].map(stroke => {
  const path = document.createElementNS(svgNamespace, "path");
  path.setAttribute("d", stroke);
  path.setAttribute("pathLength", "1");
  path.setAttribute("transform", `translate(${index * digitStride})`);
  return path;
})));
ageDrawing.setAttribute("transform", `translate(${(640 - unitOffset - 143) / 2} 296) skewX(-4)`);
unit.setAttribute("transform", `translate(${unitOffset})`);

let playing = true;
let animations = [];

function syncDrawing() {
  for (const animation of animations) animation.cancel();
  animations = [];
  toggle.hidden = reducedMotion.matches;
  const animate = playing && !reducedMotion.matches && !panel.hidden;
  drawing.toggleAttribute("data-animate", animate);
  if (!animate) return;

  let elapsed = 160;
  const strokes = [...artwork.querySelectorAll("path")].map(path => {
    const lettering = ageDrawing.contains(path);
    if (path === digitGroup.firstElementChild) elapsed += 260;
    const start = elapsed;
    const pace = lettering ? 3.2 : 1.3;
    const end = start + Math.min(760, Math.max(70, path.getTotalLength() * pace));
    elapsed = end + (lettering ? 68 : 36);
    return {path, start, end};
  });

  const fade = elapsed + 2300;
  const duration = fade + 600;
  const timing = {duration, iterations: Infinity};
  const startTime = document.timeline.currentTime;

  // Start every stroke on the same clock. Each pen-down starts after the previous pen-up.
  for (const {path, start, end} of strokes) {
    animations.push(path.animate([
      {strokeDashoffset: "1", opacity: 0, offset: 0},
      {strokeDashoffset: "1", opacity: 0, offset: start / duration},
      {strokeDashoffset: "1", opacity: 1, offset: start / duration, easing: "ease-in-out"},
      {strokeDashoffset: "0", opacity: 1, offset: end / duration},
      {strokeDashoffset: "0", opacity: 1, offset: 1}
    ], timing));
  }
  animations.push(artwork.animate([
    {opacity: 1, offset: 0},
    {opacity: 1, offset: fade / duration},
    {opacity: 0, offset: 1}
  ], timing));
  for (const animation of animations) animation.startTime = startTime;
}

toggle.addEventListener("click", () => {
  playing = !playing;
  toggle.textContent = playing ? "Stop" : "Play";
  toggle.setAttribute("aria-label", playing ? "Stop printer animation" : "Play printer animation");
  syncDrawing();
});
reducedMotion.addEventListener("change", syncDrawing);
new MutationObserver(syncDrawing).observe(panel, {attributeFilter: ["hidden"]});
syncDrawing();
