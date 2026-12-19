const reduced = () =>
  window.matchMedia("(prefers-reduced-motion: reduce)").matches;
function move(node, from = "none", duration = 165) {
  if (!node || !node.animate || reduced()) return;
  node.animate(
    [
      { transform: from, opacity: from === "none" ? 0.45 : 0.7 },
      { transform: "none", opacity: 1 },
    ],
    { duration, easing: "cubic-bezier(.2,.78,.22,1)" },
  );
}
export { reduced, move };
