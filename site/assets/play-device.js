"use strict";
// Resolve once before Godot starts. Resizing, rotating or touching a laptop screen
// must not replace its keyboard UI in the middle of a session.
(() => {
  const params = new URLSearchParams(location.search);
  const explicit = params.get('device');
  const nav = navigator;
  const ua = nav.userAgent || '';
  const appleTablet = /Mac/.test(nav.platform || '') && nav.maxTouchPoints > 1;
  const androidDesktopSite = /Linux.*(?:arm|aarch64)/i.test(nav.platform || '') && nav.maxTouchPoints > 1;
  const phoneOS = /Android|iPhone|iPad|iPod|Mobile/i.test(ua) || appleTablet || androidDesktopSite || nav.userAgentData?.mobile === true || nav.userAgentData?.platform === 'Android';
  const desktopOS = /Windows NT|CrOS/.test(ua) || (/X11/.test(ua) && !phoneOS);
  const coarseOnly = matchMedia('(pointer:coarse)').matches && !matchMedia('(any-pointer:fine)').matches;
  const automatic = !desktopOS && (phoneOS || coarseOnly);
  const mode = explicit === 'mobile' || explicit === 'desktop' ? explicit : (automatic ? 'mobile' : 'desktop');
  window.starworldMobile = mode === 'mobile';
  window.starworldDevice = Object.freeze({mode, source:explicit === mode ? 'link' : 'automatic'});
  document.body.classList.toggle('mobile', window.starworldMobile);
  window.starworldSwitchDevice = () => {
    const url = new URL(location.href);
    url.searchParams.set('device', window.starworldMobile ? 'desktop' : 'mobile');
    location.assign(url.href);
  };
  const link = document.getElementById('device-switch');
  const url = new URL(location.href);
  url.searchParams.set('device', window.starworldMobile ? 'desktop' : 'mobile');
  link.href = url.href;
  link.textContent = window.starworldMobile ? '当前：手机触控 · 切换电脑键鼠' : '当前：电脑键鼠 · 切换手机触控';
})();
