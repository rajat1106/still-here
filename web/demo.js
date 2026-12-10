/* Still Here — product page behaviour.
   The demo is a faithful simulation of the real engine's rule set, run at 20x
   so the difference is visible in a few seconds rather than five minutes. */

(() => {
  "use strict";

  const cfg = window.STILL_HERE || {};

  /* ---------- config into the page ---------- */
  const set = (sel, fn) => document.querySelectorAll(sel).forEach(fn);

  const repo = cfg.repoUrl || "";
  set("[data-repo]",     el => (el.href = repo));
  set("[data-repo-src]", el => (el.href = repo + "/tree/main/Sources/StillHere/Core"));
  set("[data-license]",  el => (el.href = repo + "/blob/main/LICENSE"));
  set("[data-mail]",     el => (el.href = "mailto:" + (cfg.supportEmail || "")));
  set("[data-clone]",    el => {
    const name = repo.split("/").pop() || "still-here";
    // One line per command — chained with && it overflowed into a scrollbar.
    el.textContent = `git clone ${repo}.git\ncd ${name}\n./Scripts/build_app.sh`;
  });

  /* ---------- the simulation ---------- */

  // These mirror the app's shipping defaults.
  const AWAY_AFTER  = 300; // seconds of stillness before a chat app says "away"
  const NUDGE_AFTER = 30;  // seconds the app waits before it steps in
  const SPEED       = 20;  // simulated seconds per real second
  const TICK_MS     = 50;
  const LINGER_MS   = 7000; // how long to sit on the finished state before looping

  const CIRCUMFERENCE = 2 * Math.PI * 50;

  const clock = s => `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, "0")}`;

  const held = s =>
    s >= 60 ? `${Math.floor(s / 60)}m ${Math.floor(s % 60)}s` : `${Math.floor(s)}s`;

  class Panel {
    constructor(root, { holds }) {
      this.root    = root;
      this.holds   = holds;
      this.arc     = root.querySelector(".dial-arc");
      this.clockEl = root.querySelector("[data-clock]");
      this.statusEl= root.querySelector("[data-status]");
      this.noteEl  = root.querySelector("[data-note]");
      this.flashEl = root.querySelector("[data-flash]");
      this.heldEl  = root.querySelector("[data-held]");
      this.nudgeEl = root.querySelector("[data-nudges]");
      this.reset();
    }

    reset() {
      this.idle = 0;
      this.elapsed = 0;
      this.nudges = 0;
      this.away = false;
      this.root.classList.remove("is-away", "is-slipping");
      this.render();
    }

    advance(dt) {
      this.idle += dt;
      this.elapsed += dt;

      if (this.holds && this.idle >= NUDGE_AFTER) {
        // The engine posts one event, which drops the system idle clock to zero.
        this.idle = 0;
        this.nudges += 1;
        this.flash();
      }

      if (!this.holds) {
        // The app itself turns amber at 60% of the threshold; mirror that so
        // the left panel visibly deteriorates rather than flipping all at once.
        this.root.classList.toggle(
          "is-slipping",
          !this.away && this.idle >= AWAY_AFTER * 0.6
        );
        if (!this.away && this.idle >= AWAY_AFTER) {
          this.away = true;
          this.root.classList.add("is-away");
          this.root.classList.remove("is-slipping");
        }
      }

      this.render();
    }

    flash() {
      if (!this.flashEl) return;
      this.flashEl.classList.remove("show");
      void this.flashEl.offsetWidth; // restart the animation
      this.flashEl.classList.add("show");
    }

    render() {
      this.clockEl.textContent = clock(this.idle);

      const spent = Math.min(1, this.idle / AWAY_AFTER);
      this.arc.style.strokeDashoffset = CIRCUMFERENCE * spent;

      if (this.holds) {
        this.statusEl.textContent = "Active";
        if (this.heldEl)  this.heldEl.textContent  = held(this.elapsed);
        if (this.nudgeEl) {
          this.nudgeEl.textContent = `${this.nudges} nudge${this.nudges === 1 ? "" : "s"}`;
        }
      } else {
        this.statusEl.textContent = this.away ? "Away" : "Active";
        this.noteEl.textContent = this.away
          ? "Your team now thinks you left."
          : `Flips to away in ${clock(AWAY_AFTER - this.idle)}.`;
      }
    }
  }

  const left  = document.querySelector('[data-panel="off"]');
  const right = document.querySelector('[data-panel="on"]');
  if (!left || !right) return;

  const panels = [new Panel(left, { holds: false }), new Panel(right, { holds: true })];

  let timer = null;
  let lingerTimer = null;
  let visible = false;

  const stop = () => {
    clearInterval(timer); timer = null;
    clearTimeout(lingerTimer); lingerTimer = null;
  };

  const restart = () => {
    stop();
    panels.forEach(p => p.reset());
    if (visible) start();
  };

  function start() {
    if (timer) return;
    const dt = (TICK_MS / 1000) * SPEED;
    timer = setInterval(() => {
      panels.forEach(p => p.advance(dt));
      // Once the point is made, hold it a moment, then run it again.
      if (panels[0].away && !lingerTimer) {
        lingerTimer = setTimeout(restart, LINGER_MS);
      }
    }, TICK_MS);
  }

  document.querySelector("[data-restart]")?.addEventListener("click", restart);

  // Reduced motion: show the finished comparison, no animation loop.
  if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) {
    const dt = AWAY_AFTER;
    panels[0].advance(dt);
    panels[1].elapsed = dt;
    panels[1].nudges = Math.floor(dt / NUDGE_AFTER);
    panels[1].idle = 12;
    panels[1].render();
    return;
  }

  // Only run while it is actually on screen — no reason to burn a laptop
  // battery animating something nobody is looking at.
  new IntersectionObserver(
    entries => {
      visible = entries[0].isIntersecting;
      visible ? start() : stop();
    },
    { threshold: 0.25 }
  ).observe(document.querySelector(".race"));
})();
