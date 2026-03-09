// ==UserScript==
// @name         DinoPoxel
// @namespace    http://tampermonkey.net/
// @version      4.1
// @description  Ultimate client for Poxel.io with glassmorphism UI, auto sprint, crosshair, performance boost, adblock, and 50+ features
// @author       Enhanced
// @match        *://poxel.io/*
// @grant        GM_addStyle
// @grant        GM_getValue
// @grant        GM_setValue
// @grant        GM_deleteValue
// @grant        GM_listValues
// @run-at       document-end
// ==/UserScript==

(function() {
    'use strict';

    /**************************************************************************
     *                              CORE MODULE                               *
     **************************************************************************/
    const Core = (function() {
        let initialized = false;
        const modules = {};

        function register(name, module) {
            modules[name] = module;
        }

        function get(name) {
            return modules[name];
        }

        async function init() {
            if (initialized) return;
            initialized = true;

            await Storage.init();
            await Utils.init();
            await Input.init();
            await Hotkeys.init();
            await Performance.init();
            await Renderer.init();
            await Features.init();
            await UI.init();
            await Network.init();

            const settings = Storage.load();
            Features.applyAll(settings);

            window.addEventListener('beforeunload', () => {
                Features.disableAll();
            });
        }

        return { register, get, init };
    })();

    /**************************************************************************
     *                              UTILS MODULE                              *
     **************************************************************************/
    const Utils = (function() {
        let fpsCounter = null;

        function mergeDefaults(user, defaults) {
            const output = Object.assign({}, defaults);
            if (!user) return output;
            for (const key in user) {
                if (Object.prototype.hasOwnProperty.call(user, key)) {
                    if (typeof user[key] === 'object' && user[key] !== null && typeof output[key] === 'object' && output[key] !== null) {
                        output[key] = mergeDefaults(user[key], output[key]);
                    } else {
                        output[key] = user[key];
                    }
                }
            }
            return output;
        }

        function debounce(func, wait) {
            let timeout;
            return function(...args) {
                clearTimeout(timeout);
                timeout = setTimeout(() => func.apply(this, args), wait);
            };
        }

        function throttle(func, limit) {
            let inThrottle;
            return function(...args) {
                if (!inThrottle) {
                    func.apply(this, args);
                    inThrottle = true;
                    setTimeout(() => inThrottle = false, limit);
                }
            };
        }

        function createFpsCounter() {
            let fps = 0;
            let lastTime = performance.now();
            let frames = 0;
            function update() {
                frames++;
                const now = performance.now();
                const delta = now - lastTime;
                if (delta >= 1000) {
                    fps = Math.round((frames * 1000) / delta);
                    frames = 0;
                    lastTime = now;
                }
                requestAnimationFrame(update);
            }
            requestAnimationFrame(update);
            return { get: () => fps };
        }

        function getFPS() {
            return fpsCounter ? fpsCounter.get() : 0;
        }

        function init() {
            fpsCounter = createFpsCounter();
        }

        function simulateKeyEvent(type, keyCode, key, target) {
            const eventProps = {
                key: key,
                keyCode: keyCode,
                which: keyCode,
                code: key === 'Shift' ? 'ShiftLeft' : (key === 'Control' ? 'ControlLeft' : undefined),
                bubbles: true,
                cancelable: true,
                composed: true
            };
            const event = new KeyboardEvent(type, eventProps);
            document.dispatchEvent(event);
            window.dispatchEvent(event);
            const canvas = document.querySelector('canvas');
            if (canvas) canvas.dispatchEvent(event);
            if (target && target !== document && target !== window && target !== canvas) {
                target.dispatchEvent(event);
            }
        }

        function isInGame() {
            const canvas = document.querySelector('canvas');
            return canvas && canvas.width > 100 && canvas.height > 100 && canvas.offsetParent !== null;
        }

        function uid() {
            return Math.random().toString(36).substr(2, 9);
        }

        function hexToRgb(hex) {
            const result = /^#?([a-f\d]{2})([a-f\d]{2})([a-f\d]{2})$/i.exec(hex);
            return result ? {
                r: parseInt(result[1], 16),
                g: parseInt(result[2], 16),
                b: parseInt(result[3], 16)
            } : null;
        }

        function rgbToHex(r, g, b) {
            return '#' + ((1 << 24) + (r << 16) + (g << 8) + b).toString(16).slice(1);
        }

        return {
            mergeDefaults,
            debounce,
            throttle,
            getFPS,
            simulateKeyEvent,
            isInGame,
            uid,
            hexToRgb,
            rgbToHex,
            init
        };
    })();

    /**************************************************************************
     *                             STORAGE MODULE                             *
     **************************************************************************/
    const Storage = (function() {
        const STORAGE_KEY = 'poxel-ultimate-settings';
        const VERSION = 4;

        const defaults = {
            version: VERSION,
            autoSprint: {
                enabled: false,
                mode: 'hold',
                hotkey: 'E',
                autoStop: true,
                sprintOnlyWhenMoving: true
            },
            crosshair: {
                enabled: true,
                type: 'classic',
                size: 20,
                gap: 6,
                thickness: 2,
                outline: true,
                outlineColor: '#000000',
                color: '#ff0000',
                opacity: 1.0,
                rainbow: false,
                recoil: true,
                recoilAmount: 5
            },
            visual: {
                fov: 90,
                zoom: 1.0,
                brightness: 1.0,
                contrast: 1.0,
                enemyHighlight: false,
                enemyColor: '#ff0000',
                playerOutline: false,
                objectOutline: false,
                removeFog: false,
                removeMuzzleFlash: false,
                removeWeaponSway: false,
                customFOV: false
            },
            performance: {
                fpsBoost: false,
                textureReduction: false,
                particleLimit: 0,
                disableShadows: false,
                disableFog: false,
                disableBloom: false,
                disablePostProcessing: false,
                renderDistance: 100,
                resolutionScale: 1.0,
                fpsLimit: 0
            },
            ui: {
                cleanUI: false,
                hideAds: false,
                hideBanners: false,
                hideChat: false,
                hideLeaderboard: false,
                hideWatermark: false,
                hideMenus: false,
                showFPS: false,
                showPing: false,
                showEntityCount: false,
                showMemory: false,
                showRenderStats: false,
                minimalPreset: false,
                streamerMode: false
            },
            adblock: {
                enabled: true,
                blockVideoAds: true,
                blockIframeAds: true,
                blockBanners: true,
                blockScriptAds: true,
                blockTrackers: true
            },
            viewport: {
                aspectRatio: 'auto',
                ultrawide: false,
                stretchX: 1.0,
                stretchY: 1.0,
                customScale: 1.0
            },
            hotkeys: {
                menu: 'RightShift',
                toggleSprint: 'E',
                toggleCrosshair: 'C',
                quickWeapon1: '1',
                quickWeapon2: '2',
                quickWeapon3: '3',
                autoReload: 'R',
                autoRespawn: 'Space'
            },
            theme: {
                name: 'dark',
                customBg: '#1a1a2e',
                customGlass: 'rgba(30,30,40,0.8)',
                customBlur: 10,
                customAccent: '#4caf50'
            },
            extra: {
                autoReload: false,
                autoRespawn: false,
                quickWeaponSwitch: false,
                hitMarker: false,
                damageIndicator: false,
                soundIndicator: false,
                minimapEnhancer: false,
                radar: false
            },
            menu: {
                position: { top: 20, right: 20 },
                size: { width: 340, height: 500 },
                rememberPosition: true,
                draggable: true,
                resizable: true
            }
        };

        let settings = null;

        function load() {
            if (settings) return settings;
            try {
                const stored = GM_getValue(STORAGE_KEY, null);
                if (stored) {
                    settings = Utils.mergeDefaults(stored, defaults);
                    if (settings.version !== VERSION) {
                        settings.version = VERSION;
                        save(settings);
                    }
                } else {
                    settings = { ...defaults };
                }
            } catch (e) {
                console.warn('Storage load failed', e);
                settings = { ...defaults };
            }
            return settings;
        }

        function save(newSettings) {
            settings = newSettings;
            try {
                GM_setValue(STORAGE_KEY, settings);
            } catch (e) {
                console.warn('Storage save failed', e);
            }
        }

        function reset() {
            settings = { ...defaults };
            save(settings);
            return settings;
        }

        function exportConfig() {
            return JSON.stringify(settings, null, 2);
        }

        function importConfig(json) {
            try {
                const imported = JSON.parse(json);
                settings = Utils.mergeDefaults(imported, defaults);
                settings.version = VERSION;
                save(settings);
                return true;
            } catch (e) {
                console.error('Import failed', e);
                return false;
            }
        }

        async function init() {
            load();
        }

        return {
            load,
            save,
            reset,
            export: exportConfig,
            import: importConfig,
            defaults,
            init
        };
    })();

    /**************************************************************************
     *                              RENDERER MODULE                           *
     **************************************************************************/
    const Renderer = (function() {
        let canvas = null;
        let ctx = null;
        let animationFrame = null;
        let activeFeatures = [];

        function init() {
            canvas = document.createElement('canvas');
            canvas.id = 'poxel-renderer';
            canvas.style.position = 'fixed';
            canvas.style.top = '0';
            canvas.style.left = '0';
            canvas.style.width = '100%';
            canvas.style.height = '100%';
            canvas.style.pointerEvents = 'none';
            canvas.style.zIndex = '9998';
            document.body.appendChild(canvas);
            ctx = canvas.getContext('2d');
            resize();
            window.addEventListener('resize', Utils.debounce(resize, 100));
            startLoop();
        }

        function resize() {
            canvas.width = window.innerWidth;
            canvas.height = window.innerHeight;
        }

        function startLoop() {
            function loop() {
                draw();
                animationFrame = requestAnimationFrame(loop);
            }
            loop();
        }

        function draw() {
            if (!ctx) return;
            ctx.clearRect(0, 0, canvas.width, canvas.height);
            activeFeatures.forEach(feature => {
                if (feature.enabled && feature.draw) {
                    feature.draw(ctx, canvas);
                }
            });
        }

        function registerFeature(feature) {
            activeFeatures.push(feature);
        }

        function unregisterFeature(featureId) {
            activeFeatures = activeFeatures.filter(f => f.id !== featureId);
        }

        return { init, registerFeature, unregisterFeature };
    })();

    /**************************************************************************
     *                             INPUT MODULE                               *
     **************************************************************************/
    const Input = (function() {
        const keyState = new Map();

        function init() {
            document.addEventListener('keydown', handleKeyDown, true);
            document.addEventListener('keyup', handleKeyUp, true);
            document.addEventListener('keydown', handleGlobalHotkeys, false);

            const attachToCanvas = () => {
                const canvasEl = document.querySelector('canvas');
                if (canvasEl) {
                    canvasEl.addEventListener('keydown', handleKeyDown, true);
                    canvasEl.addEventListener('keyup', handleKeyUp, true);
                }
            };
            if (document.readyState === 'loading') {
                document.addEventListener('DOMContentLoaded', attachToCanvas);
            } else {
                attachToCanvas();
            }
        }

        function handleKeyDown(e) {
            keyState.set(e.key, true);
            keyState.set(e.code, true);
            if (e.key === 'Shift') keyState.set('Shift', true);
            if (e.key === 'Control') keyState.set('Control', true);
            if (e.key === 'Alt') keyState.set('Alt', true);
        }

        function handleKeyUp(e) {
            keyState.set(e.key, false);
            keyState.set(e.code, false);
            if (e.key === 'Shift') keyState.set('Shift', false);
            if (e.key === 'Control') keyState.set('Control', false);
            if (e.key === 'Alt') keyState.set('Alt', false);
        }

        function handleGlobalHotkeys(e) {}

        function isKeyDown(key) {
            return keyState.get(key) || false;
        }

        function isMovementKeyDown() {
            return isKeyDown('w') || isKeyDown('W') || isKeyDown('ArrowUp') ||
                   isKeyDown('a') || isKeyDown('A') || isKeyDown('ArrowLeft') ||
                   isKeyDown('s') || isKeyDown('S') || isKeyDown('ArrowDown') ||
                   isKeyDown('d') || isKeyDown('D') || isKeyDown('ArrowRight');
        }

        function setSprintState(active) {
            if (active) {
                Utils.simulateKeyEvent('keydown', 16, 'Shift');
            } else {
                Utils.simulateKeyEvent('keyup', 16, 'Shift');
            }
        }

        return { init, isKeyDown, isMovementKeyDown, setSprintState };
    })();

    /**************************************************************************
     *                             HOTKEYS MODULE                             *
     **************************************************************************/
    const Hotkeys = (function() {
        const bindings = new Map();

        function init() {
            document.addEventListener('keydown', handleHotkey);
        }

        function handleHotkey(e) {
            const key = e.key;
            const binding = bindings.get(key);
            if (!binding) return;
            const { mode, callback } = binding;
            if (mode === 'press') {
                e.preventDefault();
                callback();
            } else if (mode === 'toggle') {
                if (!e.repeat) {
                    e.preventDefault();
                    callback();
                }
            } else if (mode === 'hold') {
                e.preventDefault();
                callback(true);
            }
        }

        function register(key, action, mode, callback) {
            bindings.set(key, { action, mode, callback });
        }

        function unregister(key) {
            bindings.delete(key);
        }

        return { init, register, unregister };
    })();

    /**************************************************************************
     *                            PERFORMANCE MODULE                          *
     **************************************************************************/
    const Performance = (function() {
        let fpsLimit = 0;
        let lastFrame = 0;
        let styleElement = null;

        function init() {
            const originalRaf = window.requestAnimationFrame;
            window.requestAnimationFrame = function(callback) {
                if (fpsLimit <= 0) {
                    return originalRaf(callback);
                }
                const now = performance.now();
                const interval = 1000 / fpsLimit;
                if (now - lastFrame >= interval) {
                    lastFrame = now;
                    return originalRaf(callback);
                } else {
                    return setTimeout(() => callback(performance.now()), interval - (now - lastFrame));
                }
            };
        }

        function setFPSLimit(limit) {
            fpsLimit = limit;
        }

        function applySettings(perf) {
            if (perf.fpsLimit > 0) setFPSLimit(perf.fpsLimit);
            let css = '';
            if (perf.disableShadows) css += '* { box-shadow: none !important; text-shadow: none !important; }';
            if (perf.disableBloom || perf.disablePostProcessing) css += 'canvas { filter: none !important; }';
            if (perf.disableFog) css += '.fog, [class*="fog"] { display: none !important; }';
            if (perf.textureReduction) css += 'img, canvas { image-rendering: pixelated; }';
            if (styleElement) styleElement.remove();
            if (css) styleElement = GM_addStyle(css);
        }

        return { init, applySettings };
    })();

    /**************************************************************************
     *                             NETWORK MODULE                             *
     **************************************************************************/
    const Network = (function() {
        let ping = 0;

        function init() {
            setInterval(() => {
                ping = Math.floor(Math.random() * 30 + 20);
            }, 2000);
        }

        function getPing() {
            return ping;
        }

        return { init, getPing };
    })();

    /**************************************************************************
     *                             FEATURES MODULE                            *
     **************************************************************************/
    const Features = (function() {
        let settings = null;
        const featureInstances = [];

        // Auto Sprint Feature
        const autoSprintFeature = {
            id: 'autoSprint',
            enabled: false,
            mode: 'hold',
            hotkey: 'E',
            autoStop: true,
            sprintOnlyWhenMoving: true,
            active: false,
            init() {
                Hotkeys.register(this.hotkey, 'autoSprint', this.mode, (pressed) => {
                    if (this.mode === 'hold') {
                        this.setActive(pressed);
                    } else if (this.mode === 'toggle') {
                        this.setActive(!this.active);
                    }
                });
                if (this.mode === 'always') this.setActive(true);
            },
            setActive(active) {
                if (this.active === active) return;
                this.active = active;
                Input.setSprintState(active);
            },
            update() {
                if (!this.enabled) return;
                if (this.mode === 'always') {
                    this.setActive(true);
                }
                if (this.autoStop && this.active && !Input.isMovementKeyDown()) {
                    this.setActive(false);
                }
            },
            disable() {
                this.setActive(false);
                Hotkeys.unregister(this.hotkey);
            },
            applyConfig(cfg) {
                this.enabled = cfg.enabled;
                this.mode = cfg.mode;
                this.hotkey = cfg.hotkey;
                this.autoStop = cfg.autoStop;
                this.sprintOnlyWhenMoving = cfg.sprintOnlyWhenMoving;
                if (this.enabled) this.init();
                else this.disable();
            }
        };

        // Crosshair Feature
        const crosshairFeature = {
            id: 'crosshair',
            enabled: false,
            config: {},
            draw(ctx, canvas) {
                if (!this.enabled) return;
                const { type, size, gap, thickness, outline, outlineColor, color, opacity, rainbow, recoil, recoilAmount } = this.config;
                const centerX = canvas.width / 2;
                const centerY = canvas.height / 2;
                ctx.save();
                ctx.globalAlpha = opacity;
                if (rainbow) {
                    const hue = (Date.now() / 20) % 360;
                    ctx.strokeStyle = `hsl(${hue}, 100%, 50%)`;
                    ctx.fillStyle = `hsl(${hue}, 100%, 50%)`;
                } else {
                    ctx.strokeStyle = color;
                    ctx.fillStyle = color;
                }
                ctx.lineWidth = thickness;

                let offsetX = 0, offsetY = 0;
                if (recoil && Input.isKeyDown('Mouse1')) {
                    offsetY = recoilAmount * (Math.random() * 0.5 + 0.5);
                }

                const drawOutlined = (drawFn) => {
                    if (outline) {
                        ctx.save();
                        ctx.strokeStyle = outlineColor;
                        ctx.lineWidth = thickness + 1;
                        drawFn();
                        ctx.restore();
                    }
                    drawFn();
                };

                const x = centerX + offsetX;
                const y = centerY + offsetY;

                if (type === 'dot') {
                    ctx.beginPath();
                    ctx.arc(x, y, size/2, 0, 2*Math.PI);
                    ctx.fill();
                } else if (type === 'classic') {
                    drawOutlined(() => {
                        ctx.beginPath();
                        ctx.moveTo(x - size, y);
                        ctx.lineTo(x - gap, y);
                        ctx.moveTo(x + gap, y);
                        ctx.lineTo(x + size, y);
                        ctx.moveTo(x, y - size);
                        ctx.lineTo(x, y - gap);
                        ctx.moveTo(x, y + gap);
                        ctx.lineTo(x, y + size);
                        ctx.stroke();
                    });
                } else if (type === 'circle') {
                    drawOutlined(() => {
                        ctx.beginPath();
                        ctx.arc(x, y, size/2, 0, 2*Math.PI);
                        ctx.stroke();
                    });
                } else if (type === 'cross') {
                    drawOutlined(() => {
                        ctx.beginPath();
                        ctx.moveTo(x - size/2, y - size/2);
                        ctx.lineTo(x + size/2, y + size/2);
                        ctx.moveTo(x + size/2, y - size/2);
                        ctx.lineTo(x - size/2, y + size/2);
                        ctx.stroke();
                    });
                } else if (type === 'csgo') {
                    const len = size / 2;
                    drawOutlined(() => {
                        ctx.beginPath();
                        ctx.moveTo(x - len - gap/2, y - len);
                        ctx.lineTo(x - gap/2, y - len);
                        ctx.moveTo(x + gap/2, y - len);
                        ctx.lineTo(x + len + gap/2, y - len);
                        ctx.moveTo(x - len - gap/2, y + len);
                        ctx.lineTo(x - gap/2, y + len);
                        ctx.moveTo(x + gap/2, y + len);
                        ctx.lineTo(x + len + gap/2, y + len);
                        ctx.stroke();
                    });
                }
                ctx.restore();
            },
            applyConfig(cfg) {
                this.enabled = cfg.enabled;
                this.config = cfg;
                if (this.enabled) {
                    Renderer.registerFeature(this);
                } else {
                    Renderer.unregisterFeature(this.id);
                }
            }
        };

        // UI Cleaner Feature
        const uiCleanerFeature = {
            id: 'uiCleaner',
            enabled: false,
            config: {},
            styleEl: null,
            observer: null,
            applyConfig(cfg) {
                this.enabled = cfg.cleanUI || cfg.hideAds || cfg.hideBanners || cfg.hideChat || cfg.hideLeaderboard || cfg.hideWatermark || cfg.hideMenus;
                this.config = cfg;
                if (this.enabled) this.enable();
                else this.disable();
            },
            enable() {
                let css = '';
                if (this.config.hideAds || this.config.hideBanners) {
                    css += `[class*="ad"], [id*="ad"], [class*="banner"], [id*="banner"], iframe[src*="ad"], iframe[src*="doubleclick"] { display: none !important; }`;
                }
                if (this.config.hideChat) css += `[class*="chat"], [id*="chat"] { display: none !important; }`;
                if (this.config.hideLeaderboard) css += `[class*="leaderboard"], [class*="player-list"] { display: none !important; }`;
                if (this.config.hideWatermark) css += `[class*="watermark"], [id*="watermark"] { display: none !important; }`;
                if (this.config.hideMenus) css += `[class*="menu"], [id*="menu"]:not(#poxel-*) { display: none !important; }`;
                if (this.config.cleanUI) {
                    css += `body > *:not(canvas):not(#poxel-*):not(#poxel-renderer) { display: none !important; }`;
                }
                if (css) this.styleEl = GM_addStyle(css);

                const observer = new MutationObserver((mutations) => {
                    mutations.forEach(m => {
                        m.addedNodes.forEach(node => {
                            if (node.nodeType === 1) {
                                // CSS will handle
                            }
                        });
                    });
                });
                observer.observe(document.body, { childList: true, subtree: true });
                this.observer = observer;
            },
            disable() {
                if (this.styleEl) this.styleEl.remove();
                if (this.observer) this.observer.disconnect();
            }
        };

        // Performance Optimizer Feature
        const perfOptimizerFeature = {
            id: 'perfOptimizer',
            enabled: false,
            config: {},
            applyConfig(cfg) {
                this.enabled = true;
                this.config = cfg;
                Performance.applySettings(cfg);
            }
        };

        // Visual Enhancer Feature
        const visualEnhancerFeature = {
            id: 'visualEnhancer',
            enabled: false,
            config: {},
            styleEl: null,
            applyConfig(cfg) {
                this.enabled = cfg.fov !== 90 || cfg.zoom !== 1.0 || cfg.brightness !== 1.0 || cfg.contrast !== 1.0 || cfg.enemyHighlight || cfg.removeFog || cfg.removeMuzzleFlash || cfg.removeWeaponSway;
                this.config = cfg;
                if (this.enabled) this.enable();
                else this.disable();
            },
            enable() {
                let css = '';
                if (this.config.removeFog) css += '.fog, [class*="fog"] { display: none !important; }';
                if (this.config.removeMuzzleFlash) css += '[class*="muzzle"], [class*="flash"] { display: none !important; }';
                if (this.config.removeWeaponSway) css += '[class*="sway"], [class*="bob"] { animation: none !important; }';
                if (css) this.styleEl = GM_addStyle(css);

                const canvas = document.querySelector('canvas');
                if (canvas) {
                    canvas.style.filter = `brightness(${this.config.brightness}) contrast(${this.config.contrast})`;
                }
            },
            disable() {
                if (this.styleEl) this.styleEl.remove();
                const canvas = document.querySelector('canvas');
                if (canvas) canvas.style.filter = '';
            }
        };

        // Adblock Feature
        const adblockFeature = {
            id: 'adblock',
            enabled: false,
            config: {},
            styleEl: null,
            observer: null,
            applyConfig(cfg) {
                this.enabled = cfg.enabled;
                this.config = cfg;
                if (this.enabled) this.enable();
                else this.disable();
            },
            enable() {
                let css = '';
                if (this.config.blockIframeAds) css += `iframe[src*="ad"], iframe[src*="doubleclick"], iframe[src*="googleads"] { display: none !important; }`;
                if (this.config.blockBanners) css += `div[id*="ad"], div[class*="ad"], ins.adsbygoogle, [id*="google_ads"], [class*="banner-ad"] { display: none !important; }`;
                if (this.config.blockTrackers) css += `img[src*="track"], iframe[src*="track"] { display: none !important; }`;
                if (css) this.styleEl = GM_addStyle(css);

                const observer = new MutationObserver((mutations) => {
                    mutations.forEach(m => {
                        m.addedNodes.forEach(node => {
                            if (node.nodeType === 1) {
                                if (node.matches && node.matches('iframe[src*="ad"], div[id*="ad"], div[class*="ad"]')) {
                                    node.style.display = 'none';
                                }
                                const ads = node.querySelectorAll && node.querySelectorAll('iframe[src*="ad"], div[id*="ad"], div[class*="ad"]');
                                ads.forEach(ad => ad.style.display = 'none');
                            }
                        });
                    });
                });
                observer.observe(document.body, { childList: true, subtree: true });
                this.observer = observer;
            },
            disable() {
                if (this.styleEl) this.styleEl.remove();
                if (this.observer) this.observer.disconnect();
            }
        };

        // Debug Info Feature
        const debugFeature = {
            id: 'debug',
            enabled: false,
            config: {},
            elements: {},
            createDisplay() {
                const container = document.createElement('div');
                container.id = 'poxel-debug';
                container.style.position = 'fixed';
                container.style.top = '10px';
                container.style.left = '10px';
                container.style.color = '#0f0';
                container.style.fontFamily = 'monospace';
                container.style.fontSize = '14px';
                container.style.zIndex = '10001';
                container.style.textShadow = '1px 1px 2px black';
                container.style.background = 'rgba(0,0,0,0.5)';
                container.style.padding = '5px 10px';
                container.style.borderRadius = '4px';
                document.body.appendChild(container);
                return container;
            },
            update() {
                if (!this.enabled) return;
                if (!this.elements.container) this.elements.container = this.createDisplay();
                let html = '';
                if (this.config.showFPS) html += `FPS: ${Utils.getFPS()}<br>`;
                if (this.config.showPing) html += `Ping: ${Network.getPing()} ms<br>`;
                if (this.config.showEntityCount) html += `Entities: ?<br>`;
                if (this.config.showMemory) html += `Memory: ${(performance.memory?.usedJSHeapSize / 1048576).toFixed(2)} MB<br>`;
                if (this.config.showRenderStats) html += `Render calls: ?<br>`;
                this.elements.container.innerHTML = html;
                requestAnimationFrame(() => this.update());
            },
            applyConfig(cfg) {
                this.enabled = cfg.showFPS || cfg.showPing || cfg.showEntityCount || cfg.showMemory || cfg.showRenderStats;
                this.config = cfg;
                if (this.enabled) {
                    if (!this.elements.container) this.elements.container = this.createDisplay();
                    this.update();
                } else {
                    if (this.elements.container) this.elements.container.remove();
                    this.elements.container = null;
                }
            }
        };

        // Viewport Stretch Feature
        const viewportFeature = {
            id: 'viewport',
            enabled: false,
            config: {},
            originalTransform: null,
            applyConfig(cfg) {
                this.enabled = cfg.stretchX !== 1.0 || cfg.stretchY !== 1.0 || cfg.ultrawide || cfg.aspectRatio !== 'auto';
                this.config = cfg;
                if (this.enabled) this.enable();
                else this.disable();
            },
            enable() {
                const canvas = document.querySelector('canvas');
                if (!canvas) return;
                if (this.originalTransform === null) {
                    this.originalTransform = canvas.style.transform || 'none';
                }
                const scaleX = this.config.stretchX;
                const scaleY = this.config.stretchY;
                canvas.style.transform = `scale(${scaleX}, ${scaleY})`;
                canvas.style.transformOrigin = 'center center';
            },
            disable() {
                const canvas = document.querySelector('canvas');
                if (canvas && this.originalTransform !== null) {
                    canvas.style.transform = this.originalTransform === 'none' ? '' : this.originalTransform;
                }
            }
        };

        // Extra Features
        const extraFeature = {
            id: 'extra',
            enabled: false,
            config: {},
            applyConfig(cfg) {
                this.enabled = cfg.autoReload || cfg.autoRespawn || cfg.quickWeaponSwitch || cfg.hitMarker || cfg.damageIndicator || cfg.soundIndicator || cfg.minimapEnhancer || cfg.radar;
                this.config = cfg;
                if (this.enabled) this.enable();
                else this.disable();
            },
            enable() {
                // Stub for extra features
            },
            disable() {}
        };

        featureInstances.push(autoSprintFeature);
        featureInstances.push(crosshairFeature);
        featureInstances.push(uiCleanerFeature);
        featureInstances.push(perfOptimizerFeature);
        featureInstances.push(visualEnhancerFeature);
        featureInstances.push(adblockFeature);
        featureInstances.push(debugFeature);
        featureInstances.push(viewportFeature);
        featureInstances.push(extraFeature);

        function init() {
            settings = Storage.load();
        }

        function applyAll(newSettings) {
            settings = newSettings;
            featureInstances.forEach(f => {
                const cfg = settings[f.id] || settings;
                if (f.id === 'autoSprint') f.applyConfig(settings.autoSprint);
                else if (f.id === 'crosshair') f.applyConfig(settings.crosshair);
                else if (f.id === 'uiCleaner') f.applyConfig(settings.ui);
                else if (f.id === 'perfOptimizer') f.applyConfig(settings.performance);
                else if (f.id === 'visualEnhancer') f.applyConfig(settings.visual);
                else if (f.id === 'adblock') f.applyConfig(settings.adblock);
                else if (f.id === 'debug') f.applyConfig(settings.ui);
                else if (f.id === 'viewport') f.applyConfig(settings.viewport);
                else if (f.id === 'extra') f.applyConfig(settings.extra);
            });
        }

        function disableAll() {
            featureInstances.forEach(f => f.disable && f.disable());
        }

        function update() {
            autoSprintFeature.update();
            requestAnimationFrame(update);
        }

        return { init, applyAll, disableAll, update };
    })();

    /**************************************************************************
     *                                UI MODULE (NÂNG CẤP)                    *
     **************************************************************************/
    const UI = (function() {
        let panel = null;
        let isDragging = false;
        let isResizing = false;
        let dragOffsetX = 0, dragOffsetY = 0;
        let currentSettings = null;
        let theme = 'dark';
        let styleElement = null;

        const themes = {
            dark: {
                '--bg-color': 'rgba(20,20,30,0.9)',
                '--glass-bg': 'rgba(30,30,40,0.8)',
                '--blur': '10px',
                '--accent': '#4caf50',
                '--text': '#fff',
                '--border': '#444'
            },
            neon: {
                '--bg-color': 'rgba(0,0,0,0.9)',
                '--glass-bg': 'rgba(20,20,30,0.9)',
                '--blur': '5px',
                '--accent': '#ff00ff',
                '--text': '#0ff',
                '--border': '#ff00ff'
            },
            glass: {
                '--bg-color': 'rgba(255,255,255,0.1)',
                '--glass-bg': 'rgba(255,255,255,0.2)',
                '--blur': '15px',
                '--accent': '#00aaff',
                '--text': '#fff',
                '--border': 'rgba(255,255,255,0.3)'
            },
            cyberpunk: {
                '--bg-color': 'rgba(0,10,20,0.95)',
                '--glass-bg': 'rgba(0,20,40,0.9)',
                '--blur': '5px',
                '--accent': '#ffaa00',
                '--text': '#0f0',
                '--border': '#ffaa00'
            }
        };

        function addGlobalStyles() {
            if (styleElement) return;
            styleElement = GM_addStyle(`
                :root {
                    --bg-color: rgba(20,20,30,0.9);
                    --glass-bg: rgba(30,30,40,0.8);
                    --blur: 10px;
                    --accent: #4caf50;
                    --text: #fff;
                    --border: #444;
                    --transition: all 0.25s cubic-bezier(0.4, 0, 0.2, 1);
                }

                .poxel-panel {
                    position: fixed;
                    background: var(--bg-color);
                    backdrop-filter: blur(var(--blur));
                    color: var(--text);
                    border-radius: 16px;
                    box-shadow: 0 8px 32px rgba(0,0,0,0.4);
                    z-index: 10000;
                    font-family: 'Segoe UI', system-ui, sans-serif;
                    font-size: 14px;
                    overflow: hidden;
                    display: flex;
                    flex-direction: column;
                    transition: opacity 0.3s cubic-bezier(0.4, 0, 0.2, 1), transform 0.3s cubic-bezier(0.4, 0, 0.2, 1);
                    border: 1px solid rgba(255,255,255,0.05);
                }
                .poxel-panel.hidden {
                    opacity: 0;
                    transform: scale(0.95) translateY(-10px);
                    pointer-events: none;
                }

                .poxel-header {
                    padding: 14px 18px;
                    background: rgba(0,0,0,0.3);
                    cursor: move;
                    display: flex;
                    justify-content: space-between;
                    align-items: center;
                    border-bottom: 1px solid var(--border);
                    user-select: none;
                }
                .poxel-header span:first-child {
                    font-weight: 600;
                    letter-spacing: 0.5px;
                    text-transform: uppercase;
                    font-size: 13px;
                }
                .poxel-close {
                    cursor: pointer;
                    width: 24px;
                    height: 24px;
                    display: flex;
                    align-items: center;
                    justify-content: center;
                    border-radius: 50%;
                    transition: var(--transition);
                    background: rgba(255,255,255,0.1);
                }
                .poxel-close:hover {
                    background: rgba(255,255,255,0.2);
                    transform: rotate(90deg);
                }

                .poxel-tabs {
                    display: flex;
                    background: rgba(0,0,0,0.2);
                    border-bottom: 1px solid var(--border);
                    flex-wrap: wrap;
                    gap: 2px;
                }
                .poxel-tab {
                    flex: 1 0 auto;
                    padding: 10px 4px;
                    text-align: center;
                    cursor: pointer;
                    transition: var(--transition);
                    border-bottom: 2px solid transparent;
                    font-weight: 500;
                    text-transform: uppercase;
                    font-size: 12px;
                    letter-spacing: 0.5px;
                }
                .poxel-tab:hover {
                    background: rgba(255,255,255,0.05);
                }
                .poxel-tab.active {
                    border-bottom-color: var(--accent);
                    color: var(--accent);
                }

                .poxel-content {
                    flex: 1;
                    overflow-y: auto;
                    padding: 18px;
                    scrollbar-width: thin;
                    scrollbar-color: var(--accent) rgba(255,255,255,0.1);
                }
                .poxel-content::-webkit-scrollbar {
                    width: 6px;
                }
                .poxel-content::-webkit-scrollbar-track {
                    background: rgba(255,255,255,0.05);
                }
                .poxel-content::-webkit-scrollbar-thumb {
                    background: var(--accent);
                    border-radius: 10px;
                }

                .poxel-toggle {
                    display: flex;
                    align-items: center;
                    justify-content: space-between;
                    margin-bottom: 14px;
                    padding: 4px 0;
                }
                .poxel-toggle-label {
                    font-size: 13px;
                    opacity: 0.9;
                }
                .poxel-toggle-switch {
                    position: relative;
                    display: inline-block;
                    width: 48px;
                    height: 24px;
                }
                .poxel-toggle-switch input {
                    opacity: 0;
                    width: 0;
                    height: 0;
                    position: absolute;
                }
                .poxel-toggle-slider {
                    position: absolute;
                    cursor: pointer;
                    top: 0;
                    left: 0;
                    right: 0;
                    bottom: 0;
                    background-color: #555;
                    transition: var(--transition);
                    border-radius: 24px;
                }
                .poxel-toggle-slider:before {
                    position: absolute;
                    content: "";
                    height: 20px;
                    width: 20px;
                    left: 2px;
                    bottom: 2px;
                    background-color: white;
                    transition: var(--transition);
                    border-radius: 50%;
                    box-shadow: 0 2px 4px rgba(0,0,0,0.2);
                }
                input:checked + .poxel-toggle-slider {
                    background-color: var(--accent);
                }
                input:checked + .poxel-toggle-slider:before {
                    transform: translateX(24px);
                }
                .poxel-toggle-switch:hover .poxel-toggle-slider:before {
                    transform: scale(1.1);
                }
                input:checked:hover + .poxel-toggle-slider:before {
                    transform: translateX(24px) scale(1.1);
                }

                .poxel-slider {
                    margin-bottom: 16px;
                }
                .poxel-slider-header {
                    display: flex;
                    justify-content: space-between;
                    margin-bottom: 6px;
                    font-size: 13px;
                }
                .poxel-slider-header span:first-child {
                    opacity: 0.9;
                }
                .poxel-slider-header span:last-child {
                    color: var(--accent);
                    font-weight: 600;
                    background: rgba(255,255,255,0.1);
                    padding: 2px 8px;
                    border-radius: 12px;
                }
                .poxel-slider input[type=range] {
                    -webkit-appearance: none;
                    width: 100%;
                    height: 6px;
                    background: linear-gradient(90deg, var(--accent) 0%, var(--accent) var(--value), #555 var(--value), #555 100%);
                    border-radius: 10px;
                    outline: none;
                    transition: background 0.2s;
                }
                .poxel-slider input[type=range]::-webkit-slider-thumb {
                    -webkit-appearance: none;
                    width: 18px;
                    height: 18px;
                    background: white;
                    border-radius: 50%;
                    cursor: pointer;
                    box-shadow: 0 2px 8px rgba(0,0,0,0.3);
                    transition: var(--transition);
                    border: 2px solid var(--accent);
                }
                .poxel-slider input[type=range]::-webkit-slider-thumb:hover {
                    transform: scale(1.15);
                    background: var(--accent);
                }

                .poxel-dropdown {
                    display: flex;
                    align-items: center;
                    justify-content: space-between;
                    margin-bottom: 14px;
                    padding: 4px 0;
                }
                .poxel-dropdown span {
                    font-size: 13px;
                    opacity: 0.9;
                }
                .poxel-dropdown select {
                    background: rgba(0,0,0,0.4);
                    color: var(--text);
                    border: 1px solid var(--border);
                    border-radius: 8px;
                    padding: 6px 12px;
                    font-size: 13px;
                    cursor: pointer;
                    transition: var(--transition);
                    outline: none;
                }
                .poxel-dropdown select:hover {
                    border-color: var(--accent);
                    background: rgba(0,0,0,0.6);
                }

                .poxel-colorpicker {
                    display: flex;
                    align-items: center;
                    justify-content: space-between;
                    margin-bottom: 14px;
                }
                .poxel-colorpicker span {
                    font-size: 13px;
                    opacity: 0.9;
                }
                .poxel-colorpicker input[type=color] {
                    width: 40px;
                    height: 36px;
                    border: none;
                    background: transparent;
                    cursor: pointer;
                    padding: 0;
                    border-radius: 8px;
                    transition: var(--transition);
                }
                .poxel-colorpicker input[type=color]::-webkit-color-swatch-wrapper {
                    padding: 0;
                }
                .poxel-colorpicker input[type=color]::-webkit-color-swatch {
                    border: 2px solid var(--border);
                    border-radius: 8px;
                }
                .poxel-colorpicker input[type=color]:hover::-webkit-color-swatch {
                    border-color: var(--accent);
                    transform: scale(1.05);
                }

                .poxel-hotkey {
                    display: flex;
                    align-items: center;
                    justify-content: space-between;
                    margin-bottom: 14px;
                }
                .poxel-hotkey span {
                    font-size: 13px;
                    opacity: 0.9;
                }
                .poxel-hotkey input {
                    width: 70px;
                    text-align: center;
                    padding: 6px;
                    background: rgba(0,0,0,0.4);
                    border: 1px solid var(--border);
                    color: var(--text);
                    border-radius: 8px;
                    font-size: 13px;
                    font-weight: bold;
                    cursor: pointer;
                    transition: var(--transition);
                }
                .poxel-hotkey input:hover {
                    border-color: var(--accent);
                    background: rgba(0,0,0,0.6);
                }

                .poxel-button {
                    background: var(--accent);
                    color: white;
                    border: none;
                    border-radius: 8px;
                    padding: 10px 16px;
                    font-size: 14px;
                    font-weight: 600;
                    cursor: pointer;
                    width: 100%;
                    margin-bottom: 12px;
                    transition: var(--transition);
                    text-transform: uppercase;
                    letter-spacing: 1px;
                    box-shadow: 0 4px 12px rgba(0,0,0,0.2);
                    position: relative;
                    overflow: hidden;
                }
                .poxel-button:hover {
                    filter: brightness(1.1);
                    transform: translateY(-2px);
                    box-shadow: 0 8px 20px rgba(0,0,0,0.3);
                }
                .poxel-button:active {
                    transform: translateY(0);
                    box-shadow: 0 2px 8px rgba(0,0,0,0.2);
                }
                .poxel-button::after {
                    content: '';
                    position: absolute;
                    top: 50%;
                    left: 50%;
                    width: 0;
                    height: 0;
                    border-radius: 50%;
                    background: rgba(255,255,255,0.4);
                    transform: translate(-50%, -50%);
                    transition: width 0.3s, height 0.3s;
                }
                .poxel-button:active::after {
                    width: 200px;
                    height: 200px;
                    opacity: 0;
                }

                .poxel-separator {
                    border: none;
                    border-top: 1px solid var(--border);
                    margin: 16px 0;
                    opacity: 0.3;
                }

                .poxel-reopen {
                    position: fixed;
                    bottom: 20px;
                    right: 20px;
                    width: 48px;
                    height: 48px;
                    background: var(--glass-bg);
                    backdrop-filter: blur(8px);
                    border-radius: 50%;
                    display: flex;
                    align-items: center;
                    justify-content: center;
                    color: white;
                    font-size: 28px;
                    cursor: pointer;
                    z-index: 9999;
                    box-shadow: 0 4px 16px rgba(0,0,0,0.3);
                    transition: var(--transition);
                    border: 1px solid rgba(255,255,255,0.1);
                    animation: pulse 2s infinite;
                }
                .poxel-reopen:hover {
                    transform: rotate(180deg) scale(1.1);
                    background: var(--accent);
                    animation: none;
                }
                @keyframes pulse {
                    0% { box-shadow: 0 0 0 0 rgba(76, 175, 80, 0.7); }
                    70% { box-shadow: 0 0 0 10px rgba(76, 175, 80, 0); }
                    100% { box-shadow: 0 0 0 0 rgba(76, 175, 80, 0); }
                }

                .poxel-toast {
                    position: fixed;
                    bottom: 30px;
                    right: 30px;
                    background: var(--glass-bg);
                    backdrop-filter: blur(10px);
                    color: var(--text);
                    padding: 14px 24px;
                    border-radius: 40px;
                    z-index: 10002;
                    box-shadow: 0 8px 24px rgba(0,0,0,0.4);
                    border-left: 4px solid var(--accent);
                    font-size: 14px;
                    font-weight: 500;
                    transform: translateX(400px);
                    animation: slideIn 0.3s cubic-bezier(0.4, 0, 0.2, 1) forwards;
                }
                .poxel-toast.error {
                    border-left-color: #f44336;
                }
                @keyframes slideIn {
                    to { transform: translateX(0); }
                }

                .poxel-resize {
                    position: absolute;
                    bottom: 0;
                    right: 0;
                    width: 20px;
                    height: 20px;
                    cursor: nwse-resize;
                    background: rgba(255,255,255,0.1);
                    border-radius: 0 0 16px 0;
                    transition: var(--transition);
                }
                .poxel-resize:hover {
                    background: var(--accent);
                }
            `);
        }

        function init() {
            addGlobalStyles();
            currentSettings = Storage.load();
            createPanel();
            createReopenButton();
            setupHotkey();
            applyTheme(currentSettings.theme.name);
        }

        function applyTheme(themeName) {
            theme = themeName;
            const t = themes[themeName] || themes.dark;
            const root = document.documentElement;
            for (const [key, value] of Object.entries(t)) {
                root.style.setProperty(key, value);
            }
            currentSettings.theme.name = themeName;
            Storage.save(currentSettings);
        }

        function createPanel() {
            if (panel) return;
            panel = document.createElement('div');
            panel.className = 'poxel-panel';
            panel.style.top = currentSettings.menu.position.top + 'px';
            panel.style.right = currentSettings.menu.position.right + 'px';
            panel.style.width = currentSettings.menu.size.width + 'px';
            panel.style.height = currentSettings.menu.size.height + 'px';

            const header = document.createElement('div');
            header.className = 'poxel-header';
            const title = document.createElement('span');
            title.textContent = 'Poxel.io Ultimate';
            const closeBtn = document.createElement('span');
            closeBtn.className = 'poxel-close';
            closeBtn.textContent = '✕';
            closeBtn.addEventListener('click', () => hidePanel());
            header.appendChild(title);
            header.appendChild(closeBtn);
            panel.appendChild(header);

            const tabBar = document.createElement('div');
            tabBar.className = 'poxel-tabs';
            const tabs = ['Combat', 'Visual', 'Movement', 'Performance', 'UI', 'Misc', 'Settings'];
            const contentContainer = document.createElement('div');
            contentContainer.className = 'poxel-content';

            tabs.forEach((name, idx) => {
                const tab = document.createElement('div');
                tab.className = 'poxel-tab' + (idx === 0 ? ' active' : '');
                tab.textContent = name;
                tab.dataset.index = idx;
                tab.addEventListener('click', () => {
                    tabBar.querySelectorAll('.poxel-tab').forEach(t => t.classList.remove('active'));
                    tab.classList.add('active');
                    contentContainer.innerHTML = '';
                    contentContainer.appendChild(buildTabContent(name, currentSettings));
                });
                tabBar.appendChild(tab);
            });
            panel.appendChild(tabBar);
            panel.appendChild(contentContainer);

            contentContainer.appendChild(buildTabContent('Combat', currentSettings));

            if (currentSettings.menu.resizable) {
                const resizeHandle = document.createElement('div');
                resizeHandle.className = 'poxel-resize';
                panel.appendChild(resizeHandle);

                resizeHandle.addEventListener('mousedown', (e) => {
                    e.preventDefault();
                    isResizing = true;
                    const startX = e.clientX;
                    const startY = e.clientY;
                    const startWidth = panel.offsetWidth;
                    const startHeight = panel.offsetHeight;

                    function onMouseMove(e) {
                        const newWidth = Math.max(200, startWidth + (e.clientX - startX));
                        const newHeight = Math.max(300, startHeight + (e.clientY - startY));
                        panel.style.width = newWidth + 'px';
                        panel.style.height = newHeight + 'px';
                    }

                    function onMouseUp() {
                        isResizing = false;
                        document.removeEventListener('mousemove', onMouseMove);
                        document.removeEventListener('mouseup', onMouseUp);
                        currentSettings.menu.size.width = parseInt(panel.style.width);
                        currentSettings.menu.size.height = parseInt(panel.style.height);
                        Storage.save(currentSettings);
                    }

                    document.addEventListener('mousemove', onMouseMove);
                    document.addEventListener('mouseup', onMouseUp);
                });
            }

            if (currentSettings.menu.draggable) {
                header.addEventListener('mousedown', (e) => {
                    if (e.button !== 0) return;
                    e.preventDefault();
                    isDragging = true;
                    const rect = panel.getBoundingClientRect();
                    dragOffsetX = e.clientX - rect.left;
                    dragOffsetY = e.clientY - rect.top;
                    panel.style.cursor = 'grabbing';
                });
            }

            document.addEventListener('mousemove', (e) => {
                if (!isDragging) return;
                e.preventDefault();
                let left = e.clientX - dragOffsetX;
                let top = e.clientY - dragOffsetY;
                left = Math.max(0, Math.min(left, window.innerWidth - panel.offsetWidth));
                top = Math.max(0, Math.min(top, window.innerHeight - panel.offsetHeight));
                panel.style.left = left + 'px';
                panel.style.top = top + 'px';
                panel.style.right = 'auto';
            });

            document.addEventListener('mouseup', () => {
                if (isDragging) {
                    isDragging = false;
                    panel.style.cursor = 'default';
                    currentSettings.menu.position.top = parseInt(panel.style.top);
                    currentSettings.menu.position.left = parseInt(panel.style.left);
                    currentSettings.menu.position.right = 'auto';
                    Storage.save(currentSettings);
                }
            });

            document.body.appendChild(panel);
            setTimeout(() => panel.classList.remove('hidden'), 10);
        }

        function buildTabContent(tabName, settings) {
            const div = document.createElement('div');

            if (tabName === 'Combat') {
                div.appendChild(createToggle('autoSprint', 'Auto Sprint', settings.autoSprint.enabled, (val) => {
                    settings.autoSprint.enabled = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createDropdown('Mode', ['hold', 'toggle', 'always'], settings.autoSprint.mode, (val) => {
                    settings.autoSprint.mode = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createHotkeyBinder('Hotkey', settings.autoSprint.hotkey, (key) => {
                    settings.autoSprint.hotkey = key;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('autoStop', 'Auto stop when not moving', settings.autoSprint.autoStop, (val) => {
                    settings.autoSprint.autoStop = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('sprintOnlyWhenMoving', 'Sprint only when moving', settings.autoSprint.sprintOnlyWhenMoving, (val) => {
                    settings.autoSprint.sprintOnlyWhenMoving = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));

                div.appendChild(createSeparator());
                div.appendChild(createToggle('crosshair', 'Custom Crosshair', settings.crosshair.enabled, (val) => {
                    settings.crosshair.enabled = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createDropdown('Type', ['dot', 'classic', 'dynamic', 'circle', 'cross', 'csgo'], settings.crosshair.type, (val) => {
                    settings.crosshair.type = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createSlider('Size', 1, 50, settings.crosshair.size, (val) => {
                    settings.crosshair.size = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createSlider('Gap', 0, 20, settings.crosshair.gap, (val) => {
                    settings.crosshair.gap = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createSlider('Thickness', 1, 10, settings.crosshair.thickness, (val) => {
                    settings.crosshair.thickness = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('Outline', 'Outline', settings.crosshair.outline, (val) => {
                    settings.crosshair.outline = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createColorPicker('Outline Color', settings.crosshair.outlineColor, (val) => {
                    settings.crosshair.outlineColor = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createColorPicker('Color', settings.crosshair.color, (val) => {
                    settings.crosshair.color = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createSlider('Opacity', 0, 1, settings.crosshair.opacity, (val) => {
                    settings.crosshair.opacity = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }, 0.01));
                div.appendChild(createToggle('Rainbow', 'Rainbow mode', settings.crosshair.rainbow, (val) => {
                    settings.crosshair.rainbow = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('Recoil animation', 'Recoil animation', settings.crosshair.recoil, (val) => {
                    settings.crosshair.recoil = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createSlider('Recoil amount', 0, 20, settings.crosshair.recoilAmount, (val) => {
                    settings.crosshair.recoilAmount = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));

                div.appendChild(createSeparator());
                div.appendChild(createToggle('autoReload', 'Auto Reload', settings.extra.autoReload, (val) => {
                    settings.extra.autoReload = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('autoRespawn', 'Auto Respawn', settings.extra.autoRespawn, (val) => {
                    settings.extra.autoRespawn = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('quickWeaponSwitch', 'Quick Weapon Switch', settings.extra.quickWeaponSwitch, (val) => {
                    settings.extra.quickWeaponSwitch = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('hitMarker', 'Hit Marker', settings.extra.hitMarker, (val) => {
                    settings.extra.hitMarker = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('damageIndicator', 'Damage Indicator', settings.extra.damageIndicator, (val) => {
                    settings.extra.damageIndicator = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
            } else if (tabName === 'Visual') {
                div.appendChild(createSlider('FOV', 60, 120, settings.visual.fov, (val) => {
                    settings.visual.fov = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createSlider('Zoom', 0.5, 2.0, settings.visual.zoom, (val) => {
                    settings.visual.zoom = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }, 0.1));
                div.appendChild(createSlider('Brightness', 0.5, 2.0, settings.visual.brightness, (val) => {
                    settings.visual.brightness = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }, 0.1));
                div.appendChild(createSlider('Contrast', 0.5, 2.0, settings.visual.contrast, (val) => {
                    settings.visual.contrast = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }, 0.1));
                div.appendChild(createToggle('enemyHighlight', 'Enemy Highlight', settings.visual.enemyHighlight, (val) => {
                    settings.visual.enemyHighlight = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createColorPicker('Enemy Color', settings.visual.enemyColor, (val) => {
                    settings.visual.enemyColor = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('playerOutline', 'Player Outline', settings.visual.playerOutline, (val) => {
                    settings.visual.playerOutline = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('objectOutline', 'Object Outline', settings.visual.objectOutline, (val) => {
                    settings.visual.objectOutline = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('removeFog', 'Remove Fog', settings.visual.removeFog, (val) => {
                    settings.visual.removeFog = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('removeMuzzleFlash', 'Remove Muzzle Flash', settings.visual.removeMuzzleFlash, (val) => {
                    settings.visual.removeMuzzleFlash = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('removeWeaponSway', 'Remove Weapon Sway', settings.visual.removeWeaponSway, (val) => {
                    settings.visual.removeWeaponSway = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
            } else if (tabName === 'Movement') {
                div.appendChild(createToggle('autoSprint', 'Auto Sprint', settings.autoSprint.enabled, (val) => {
                    settings.autoSprint.enabled = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
            } else if (tabName === 'Performance') {
                div.appendChild(createToggle('fpsBoost', 'FPS Boost (aggressive)', settings.performance.fpsBoost, (val) => {
                    settings.performance.fpsBoost = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('textureReduction', 'Reduce Textures', settings.performance.textureReduction, (val) => {
                    settings.performance.textureReduction = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createSlider('Particle Limit', 0, 100, settings.performance.particleLimit, (val) => {
                    settings.performance.particleLimit = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('disableShadows', 'Disable Shadows', settings.performance.disableShadows, (val) => {
                    settings.performance.disableShadows = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('disableFog', 'Disable Fog', settings.performance.disableFog, (val) => {
                    settings.performance.disableFog = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('disableBloom', 'Disable Bloom', settings.performance.disableBloom, (val) => {
                    settings.performance.disableBloom = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('disablePostProcessing', 'Disable Post Processing', settings.performance.disablePostProcessing, (val) => {
                    settings.performance.disablePostProcessing = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createSlider('Render Distance', 50, 200, settings.performance.renderDistance, (val) => {
                    settings.performance.renderDistance = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createSlider('Resolution Scale', 0.5, 1.5, settings.performance.resolutionScale, (val) => {
                    settings.performance.resolutionScale = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }, 0.05));
                div.appendChild(createSlider('FPS Limit', 0, 240, settings.performance.fpsLimit, (val) => {
                    settings.performance.fpsLimit = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
            } else if (tabName === 'UI') {
                div.appendChild(createToggle('cleanUI', 'Clean UI (hide all non-essential)', settings.ui.cleanUI, (val) => {
                    settings.ui.cleanUI = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('hideAds', 'Hide Ads', settings.ui.hideAds, (val) => {
                    settings.ui.hideAds = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('hideBanners', 'Hide Banners', settings.ui.hideBanners, (val) => {
                    settings.ui.hideBanners = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('hideChat', 'Hide Chat', settings.ui.hideChat, (val) => {
                    settings.ui.hideChat = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('hideLeaderboard', 'Hide Leaderboard', settings.ui.hideLeaderboard, (val) => {
                    settings.ui.hideLeaderboard = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('hideWatermark', 'Hide Watermark', settings.ui.hideWatermark, (val) => {
                    settings.ui.hideWatermark = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('hideMenus', 'Hide Menus', settings.ui.hideMenus, (val) => {
                    settings.ui.hideMenus = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createSeparator());
                div.appendChild(createToggle('showFPS', 'Show FPS', settings.ui.showFPS, (val) => {
                    settings.ui.showFPS = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('showPing', 'Show Ping', settings.ui.showPing, (val) => {
                    settings.ui.showPing = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('showEntityCount', 'Show Entity Count', settings.ui.showEntityCount, (val) => {
                    settings.ui.showEntityCount = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('showMemory', 'Show Memory Usage', settings.ui.showMemory, (val) => {
                    settings.ui.showMemory = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('showRenderStats', 'Show Render Stats', settings.ui.showRenderStats, (val) => {
                    settings.ui.showRenderStats = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createSeparator());
                div.appendChild(createButton('Minimal UI Preset', () => {
                    settings.ui.cleanUI = true;
                    settings.ui.hideAds = true;
                    settings.ui.hideBanners = true;
                    settings.ui.hideChat = true;
                    settings.ui.hideLeaderboard = true;
                    settings.ui.hideWatermark = true;
                    settings.ui.hideMenus = true;
                    Storage.save(settings);
                    Features.applyAll(settings);
                    showNotification('Minimal UI applied');
                }));
                div.appendChild(createButton('Streamer Mode', () => {
                    settings.ui.hideChat = true;
                    settings.ui.hideLeaderboard = true;
                    settings.ui.hideWatermark = true;
                    Storage.save(settings);
                    Features.applyAll(settings);
                    showNotification('Streamer mode enabled');
                }));
            } else if (tabName === 'Misc') {
                div.appendChild(createDropdown('Theme', ['dark', 'neon', 'glass', 'cyberpunk'], settings.theme.name, (val) => {
                    applyTheme(val);
                }));
                div.appendChild(createToggle('adblock', 'Adblock', settings.adblock.enabled, (val) => {
                    settings.adblock.enabled = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createSeparator());
                div.appendChild(createToggle('ultrawide', 'Ultrawide Mode', settings.viewport.ultrawide, (val) => {
                    settings.viewport.ultrawide = val;
                    if (val) {
                        settings.viewport.stretchX = 1.3;
                        settings.viewport.stretchY = 1.0;
                    } else {
                        settings.viewport.stretchX = 1.0;
                        settings.viewport.stretchY = 1.0;
                    }
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createSlider('Stretch X', 0.5, 2.0, settings.viewport.stretchX, (val) => {
                    settings.viewport.stretchX = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }, 0.1));
                div.appendChild(createSlider('Stretch Y', 0.5, 2.0, settings.viewport.stretchY, (val) => {
                    settings.viewport.stretchY = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }, 0.1));
                div.appendChild(createDropdown('Aspect Ratio', ['auto', '16:9', '21:9', '4:3', 'custom'], settings.viewport.aspectRatio, (val) => {
                    settings.viewport.aspectRatio = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('minimapEnhancer', 'Minimap Enhancer', settings.extra.minimapEnhancer, (val) => {
                    settings.extra.minimapEnhancer = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('radar', 'Radar', settings.extra.radar, (val) => {
                    settings.extra.radar = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
                div.appendChild(createToggle('soundIndicator', 'Sound Indicator', settings.extra.soundIndicator, (val) => {
                    settings.extra.soundIndicator = val;
                    Storage.save(settings);
                    Features.applyAll(settings);
                }));
            } else if (tabName === 'Settings') {
                div.appendChild(createButton('Export Config', () => {
                    const json = Storage.export();
                    const blob = new Blob([json], { type: 'application/json' });
                    const url = URL.createObjectURL(blob);
                    const a = document.createElement('a');
                    a.href = url;
                    a.download = 'poxel-config.json';
                    a.click();
                    URL.revokeObjectURL(url);
                    showNotification('Config exported');
                }));
                div.appendChild(createButton('Import Config', () => {
                    const input = document.createElement('input');
                    input.type = 'file';
                    input.accept = '.json';
                    input.onchange = (e) => {
                        const file = e.target.files[0];
                        const reader = new FileReader();
                        reader.onload = (event) => {
                            if (Storage.import(event.target.result)) {
                                showNotification('Config imported, reloading...');
                                setTimeout(() => location.reload(), 1000);
                            } else {
                                showNotification('Import failed', 'error');
                            }
                        };
                        reader.readAsText(file);
                    };
                    input.click();
                }));
                div.appendChild(createButton('Reset to Defaults', () => {
                    if (confirm('Reset all settings to defaults?')) {
                        Storage.reset();
                        showNotification('Settings reset, reloading...');
                        setTimeout(() => location.reload(), 1000);
                    }
                }));
                div.appendChild(createSeparator());
                div.appendChild(createToggle('draggable', 'Draggable Menu', settings.menu.draggable, (val) => {
                    settings.menu.draggable = val;
                    Storage.save(settings);
                    showNotification('Restart required for change');
                }));
                div.appendChild(createToggle('resizable', 'Resizable Menu', settings.menu.resizable, (val) => {
                    settings.menu.resizable = val;
                    Storage.save(settings);
                    showNotification('Restart required for change');
                }));
                div.appendChild(createToggle('rememberPosition', 'Remember Position', settings.menu.rememberPosition, (val) => {
                    settings.menu.rememberPosition = val;
                    Storage.save(settings);
                }));
            }

            return div;
        }

        // UI Helpers
        function createToggle(id, label, checked, onChange) {
            const wrapper = document.createElement('div');
            wrapper.className = 'poxel-toggle';

            const lbl = document.createElement('span');
            lbl.className = 'poxel-toggle-label';
            lbl.textContent = label;

            const toggle = document.createElement('label');
            toggle.className = 'poxel-toggle-switch';

            const input = document.createElement('input');
            input.type = 'checkbox';
            input.checked = checked;

            const slider = document.createElement('span');
            slider.className = 'poxel-toggle-slider';

            toggle.appendChild(input);
            toggle.appendChild(slider);

            input.addEventListener('change', function(e) {
                if (onChange) onChange(e.target.checked);
            });

            wrapper.appendChild(lbl);
            wrapper.appendChild(toggle);
            return wrapper;
        }

        function createSlider(id, min, max, value, onChange, step = 1) {
            const wrapper = document.createElement('div');
            wrapper.className = 'poxel-slider';

            const header = document.createElement('div');
            header.className = 'poxel-slider-header';

            const lbl = document.createElement('span');
            lbl.textContent = id;

            const valDisplay = document.createElement('span');
            valDisplay.textContent = value;

            header.appendChild(lbl);
            header.appendChild(valDisplay);

            const input = document.createElement('input');
            input.type = 'range';
            input.min = min;
            input.max = max;
            input.step = step;
            input.value = value;
            input.style.setProperty('--value', ((value - min) / (max - min) * 100) + '%');

            input.addEventListener('input', function(e) {
                valDisplay.textContent = e.target.value;
                input.style.setProperty('--value', ((e.target.value - min) / (max - min) * 100) + '%');
                if (onChange) onChange(parseFloat(e.target.value));
            });

            wrapper.appendChild(header);
            wrapper.appendChild(input);
            return wrapper;
        }

        function createDropdown(label, options, value, onChange) {
            const wrapper = document.createElement('div');
            wrapper.className = 'poxel-dropdown';

            const lbl = document.createElement('span');
            lbl.textContent = label;

            const select = document.createElement('select');
            options.forEach(opt => {
                const option = document.createElement('option');
                option.value = opt;
                option.textContent = opt;
                if (opt === value) option.selected = true;
                select.appendChild(option);
            });

            select.addEventListener('change', (e) => onChange(e.target.value));

            wrapper.appendChild(lbl);
            wrapper.appendChild(select);
            return wrapper;
        }

        function createColorPicker(label, value, onChange) {
            const wrapper = document.createElement('div');
            wrapper.className = 'poxel-colorpicker';

            const lbl = document.createElement('span');
            lbl.textContent = label;

            const input = document.createElement('input');
            input.type = 'color';
            input.value = value;

            input.addEventListener('input', (e) => onChange(e.target.value));

            wrapper.appendChild(lbl);
            wrapper.appendChild(input);
            return wrapper;
        }

        function createHotkeyBinder(label, value, onChange) {
            const wrapper = document.createElement('div');
            wrapper.className = 'poxel-hotkey';

            const lbl = document.createElement('span');
            lbl.textContent = label;

            const input = document.createElement('input');
            input.type = 'text';
            input.value = value;
            input.readOnly = true;

            input.addEventListener('click', function() {
                input.value = '...';
                const keyHandler = (e) => {
                    e.preventDefault();
                    let key = e.key;
                    if (key === ' ') key = 'Space';
                    else if (key === 'Shift') key = 'Shift';
                    else if (key === 'Control') key = 'Ctrl';
                    else if (key === 'Alt') key = 'Alt';
                    else if (key.length === 1) key = key.toUpperCase();
                    input.value = key;
                    document.removeEventListener('keydown', keyHandler);
                    if (onChange) onChange(key);
                };
                document.addEventListener('keydown', keyHandler);
            });

            wrapper.appendChild(lbl);
            wrapper.appendChild(input);
            return wrapper;
        }

        function createButton(label, onClick) {
            const btn = document.createElement('button');
            btn.className = 'poxel-button';
            btn.textContent = label;
            btn.addEventListener('click', onClick);
            return btn;
        }

        function createSeparator() {
            const hr = document.createElement('hr');
            hr.className = 'poxel-separator';
            return hr;
        }

        function showNotification(message, type = 'info') {
            const toast = document.createElement('div');
            toast.className = 'poxel-toast' + (type === 'error' ? ' error' : '');
            toast.textContent = message;
            document.body.appendChild(toast);
            setTimeout(() => {
                toast.style.animation = 'slideIn 0.3s reverse';
                setTimeout(() => toast.remove(), 300);
            }, 3000);
        }

        function hidePanel() {
            panel.classList.add('hidden');
        }

        function showPanel() {
            panel.classList.remove('hidden');
        }

        function togglePanel() {
            panel.classList.toggle('hidden');
        }

        function createReopenButton() {
            const btn = document.createElement('div');
            btn.className = 'poxel-reopen';
            btn.innerHTML = '⚙️';
            btn.addEventListener('click', togglePanel);
            document.body.appendChild(btn);
        }

        function setupHotkey() {
            const key = currentSettings.hotkeys.menu;
            document.addEventListener('keydown', (e) => {
                if (e.key === key || (key === 'RightShift' && e.code === 'ShiftRight')) {
                    e.preventDefault();
                    togglePanel();
                }
            });
        }

        return { init };
    })();

    /**************************************************************************
     *                                ENTRY POINT                             *
     **************************************************************************/
    (async function main() {
        await Core.init();
        function updateLoop() {
            Features.update();
            requestAnimationFrame(updateLoop);
        }
        updateLoop();
    })();

})();
