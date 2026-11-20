export function slide(element, keyframes) {
  const style = getComputedStyle(element)
  const duration = parseFloat(style.getPropertyValue("--panel-slide")) * 1000
  return element.animate(keyframes, { duration, easing: style.getPropertyValue("--ease").trim() }).finished
}
