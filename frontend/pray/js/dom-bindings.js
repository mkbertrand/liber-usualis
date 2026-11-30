// Generic DOM helpers used by the pray page's signal bindings.

// An inline display override, so the stylesheet's display value applies again when shown
export function setShown(element, shown) {
  element.style.display = shown ? '' : 'none';
}

export function labelFor(input) {
  return document.querySelector(`label[for="${input.id}"]`);
}
