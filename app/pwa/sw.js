/* VAI & VEM PWA — service worker de teste.
   Cacheia apenas o app shell (página, manifesto, ícones e página offline).
   NÃO cacheia dados de pedidos/cadastro: os dados desta versão são de
   demonstração e reiniciam ao reabrir, igual ao protótipo aprovado.
   Ao publicar uma versão nova, aumente CACHE_VERSION para forçar a troca. */
"use strict";
var CACHE_VERSION = "vai-e-vem-pwa-v1";
var APP_SHELL = [
  "./",
  "./index.html",
  "./manifest.webmanifest",
  "./offline.html",
  "./icons/icon-192.png",
  "./icons/icon-512.png",
  "./icons/icon-maskable-512.png"
];

self.addEventListener("install", function (event) {
  event.waitUntil(
    caches.open(CACHE_VERSION)
      .then(function (cache) { return cache.addAll(APP_SHELL); })
      .then(function () { return self.skipWaiting(); })
  );
});

self.addEventListener("activate", function (event) {
  event.waitUntil(
    caches.keys().then(function (keys) {
      return Promise.all(keys.map(function (key) {
        return key === CACHE_VERSION ? null : caches.delete(key);
      }));
    }).then(function () { return self.clients.claim(); })
  );
});

self.addEventListener("fetch", function (event) {
  var req = event.request;
  if (req.method !== "GET") return;
  var url = new URL(req.url);
  /* Só o mesmo domínio entra no cache; fontes/rotas externas vão direto à rede. */
  if (url.origin !== self.location.origin) return;
  if (req.mode === "navigate") {
    /* Página: rede primeiro (atualização chega rápido), cache/offline se cair. */
    event.respondWith(
      fetch(req).then(function (res) {
        var copy = res.clone();
        caches.open(CACHE_VERSION).then(function (cache) { cache.put("./index.html", copy); });
        return res;
      }).catch(function () {
        return caches.match("./index.html").then(function (cached) {
          return cached || caches.match("./offline.html");
        });
      })
    );
    return;
  }
  event.respondWith(
    caches.match(req).then(function (cached) {
      return cached || fetch(req).then(function (res) {
        var copy = res.clone();
        caches.open(CACHE_VERSION).then(function (cache) { cache.put(req, copy); });
        return res;
      });
    })
  );
});
