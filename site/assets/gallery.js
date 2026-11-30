'use strict';
let active;
document.addEventListener('click', event => {
  const link = event.target.closest('.gallery-play');
  if (!link || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;
  event.preventDefault();
  if (active) {
    active.video.pause();
    active.video.remove();
    active.image.hidden = false;
    active.link.hidden = false;
    active.picture.hidden = false;
  }
  const picture = link.previousElementSibling;
  const image = picture.querySelector("img"), video = document.createElement('video');
  video.controls = true;
  video.playsInline = true;
  video.muted = true;
  video.loop = true;
  video.poster = image.currentSrc;
  video.src = link.href;
  video.setAttribute('aria-label', image.alt);
  image.hidden = link.hidden = true;
  picture.hidden = true;
  link.after(video);
  active = {video, image, link, picture};
  video.play().catch(() => {});
});
document.addEventListener('visibilitychange', () => { if (document.hidden) active?.video.pause(); });
