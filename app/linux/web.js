'use strict';

const handoffStage = document.querySelector('#stage');
function openCodex() {
  window.location.replace('https://chatgpt.com/codex');
}
const observer = new MutationObserver(() => {
  if (handoffStage.dataset.complete === 'true') openCodex();
});
observer.observe(handoffStage, { attributes: true, attributeFilter: ['data-complete'] });
if (handoffStage.dataset.complete === 'true') openCodex();
// The handoff still works if the local browser cannot decode an illustration.
setTimeout(openCodex, 10000);
