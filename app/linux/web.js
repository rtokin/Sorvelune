'use strict';

const stage = document.querySelector('#stage');
function openCodex() {
  window.location.replace('https://chatgpt.com/codex');
}
const observer = new MutationObserver(() => {
  if (stage.dataset.complete === 'true') openCodex();
});
observer.observe(stage, { attributes: true, attributeFilter: ['data-complete'] });
if (stage.dataset.complete === 'true') openCodex();
// The handoff still works if the local browser cannot decode an illustration.
setTimeout(openCodex, 10000);
