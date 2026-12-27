import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = {
    preset: { type: String, default: "clean_minimal" }
  }

  connect() {
    if (this.presetValue === "clean_minimal") return
    if (window.matchMedia?.("(prefers-reduced-motion: reduce)").matches) return

    this.canvas = this.element
    this.ctx = this.canvas.getContext("2d")
    if (!this.ctx) return

    this.pointerX = 0
    this.pointerY = 0
    this.rafId = null
    this.particles = []
    this.rockets = []
    this.sparks = []
    this.puffs = []
    this.lastLaunchAt = 0
    this.lastPuffAt = 0

    this.resizeHandler = () => this.resize()
    this.pointerHandler = (event) => {
      const w = Math.max(window.innerWidth, 1)
      const h = Math.max(window.innerHeight, 1)
      this.pointerX = (event.clientX / w - 0.5) * 2
      this.pointerY = (event.clientY / h - 0.5) * 2
    }

    this.resize()
    this.seedScene()

    window.addEventListener("resize", this.resizeHandler, { passive: true })
    window.addEventListener("pointermove", this.pointerHandler, { passive: true })

    this.loop(performance.now())
  }

  disconnect() {
    if (this.rafId) cancelAnimationFrame(this.rafId)
    if (this.resizeHandler) window.removeEventListener("resize", this.resizeHandler)
    if (this.pointerHandler) window.removeEventListener("pointermove", this.pointerHandler)
  }

  resize() {
    const dpr = Math.min(window.devicePixelRatio || 1, 1.5)
    this.width = window.innerWidth
    this.height = window.innerHeight
    this.canvas.width = Math.floor(this.width * dpr)
    this.canvas.height = Math.floor(this.height * dpr)
    this.ctx.setTransform(dpr, 0, 0, dpr, 0, 0)
  }

  seedScene() {
    const isMobile = this.width < 640
    const preset = this.presetValue

    if (preset === "winter_frost") {
      const snowCount = isMobile ? 16 : 30
      const leafCount = isMobile ? 6 : 12
      this.particles = [
        ...Array.from({ length: snowCount }, () => this.createSnowflake(true)),
        ...Array.from({ length: leafCount }, () => this.createHollyLeaf(true))
      ]
    } else if (preset === "diwali_gold") {
      const flameCount = isMobile ? 10 : 18
      this.particles = Array.from({ length: flameCount }, () => this.createDiyaMote(true))
      this.launchRocket(true)
    } else if (preset === "holi_prism") {
      const petalCount = isMobile ? 14 : 26
      this.particles = Array.from({ length: petalCount }, () => this.createHoliPetal(true))
      this.spawnGulalPuff(true)
      this.spawnGulalPuff(true)
    } else if (preset === "new_year_midnight") {
      const confettiCount = isMobile ? 18 : 34
      const starCount = isMobile ? 10 : 18
      this.particles = [
        ...Array.from({ length: confettiCount }, () => this.createConfetti(true)),
        ...Array.from({ length: starCount }, () => this.createStarburst())
      ]
      this.launchRocket(true)
    } else if (preset === "black_friday_obsidian") {
      const shardCount = isMobile ? 10 : 20
      this.particles = Array.from({ length: shardCount }, () => this.createMetallicShard(true))
    }
  }

  // --- Winter / Christmas: 6-point snowflakes & tumbling evergreen holly leaves ---
  createSnowflake(randomY = false) {
    const depth = 0.4 + Math.random() * 0.6
    return {
      kind: "snowflake",
      x: Math.random() * this.width,
      y: randomY ? Math.random() * this.height : -18,
      depth,
      size: 5 + depth * 6,
      vy: 0.45 + depth * 0.75,
      vx: (Math.random() - 0.5) * 0.35,
      angle: Math.random() * Math.PI * 2,
      spin: (Math.random() - 0.5) * 0.014,
      phase: Math.random() * Math.PI * 2,
      alpha: 0.28 + depth * 0.42
    }
  }

  createHollyLeaf(randomY = false) {
    const depth = 0.45 + Math.random() * 0.55
    return {
      kind: "holly_leaf",
      x: Math.random() * this.width,
      y: randomY ? Math.random() * this.height : -26,
      depth,
      size: 9 + depth * 8,
      vy: 0.55 + depth * 0.65,
      vx: (Math.random() - 0.5) * 0.5,
      angle: Math.random() * Math.PI * 2,
      spin: (Math.random() - 0.5) * 0.02,
      flip: Math.random() * Math.PI * 2,
      flipSpeed: 0.018 + Math.random() * 0.018,
      phase: Math.random() * Math.PI * 2,
      hasBerry: Math.random() > 0.35,
      alpha: 0.4 + depth * 0.35
    }
  }

  // --- Diwali: Real firecracker rockets + radial spark bursts + warm diya flame motes ---
  createDiyaMote(randomY = false) {
    const depth = 0.35 + Math.random() * 0.65
    return {
      kind: "diya_mote",
      x: Math.random() * this.width,
      y: randomY ? Math.random() * this.height : this.height + 16,
      depth,
      size: 4 + depth * 4,
      vy: -(0.35 + depth * 0.55),
      vx: (Math.random() - 0.5) * 0.25,
      phase: Math.random() * Math.PI * 2,
      alpha: 0.26 + depth * 0.36
    }
  }

  launchRocket(initial = false) {
    const isNewYear = this.presetValue === "new_year_midnight"
    const palettes = isNewYear
      ? [ [ "#FDE68A", "#FEF3C7", "#E5E7EB" ], [ "#F5D07F", "#FFFFFF", "#94A3B8" ] ]
      : [ [ "#FBBF24", "#F59E0B", "#FEF08A" ], [ "#FB923C", "#FACC15", "#F87171" ], [ "#FDE047", "#F59E0B", "#FFFFFF" ] ]
    const colors = palettes[Math.floor(Math.random() * palettes.length)]
    const startX = this.width * (0.14 + Math.random() * 0.72)
    const targetY = this.height * (0.12 + Math.random() * 0.28)

    if (initial) {
      this.explodeFirework(startX, targetY, colors)
      return
    }

    this.rockets.push({
      x: startX,
      y: this.height + 10,
      targetY,
      vy: -(4.2 + Math.random() * 1.8),
      vx: (Math.random() - 0.5) * 0.8,
      colors,
      trail: []
    })
  }

  explodeFirework(x, y, colors) {
    const count = this.width < 640 ? 22 : 34
    for (let i = 0; i < count; i++) {
      const angle = (Math.PI * 2 * i) / count + (Math.random() - 0.5) * 0.14
      const speed = 1.4 + Math.random() * 2.8
      this.sparks.push({
        x,
        y,
        vx: Math.cos(angle) * speed,
        vy: Math.sin(angle) * speed,
        life: 1,
        decay: 0.011 + Math.random() * 0.008,
        size: 1.6 + Math.random() * 1.6,
        color: colors[i % colors.length],
        trail: []
      })
    }
  }

  // --- Holi: Dynamic thrown gulal color splashes bursting from bottom corners ---
  spawnGulalPuff(initial = false) {
    const palette = [
      { rgb: [ 236, 72, 153 ], hex: "#EC4899" },  // Gulal Magenta
      { rgb: [ 245, 158, 11 ], hex: "#F59E0B" },  // Marigold Yellow
      { rgb: [ 14, 165, 233 ], hex: "#0EA5E9" },  // Peacock Cyan
      { rgb: [ 168, 85, 247 ], hex: "#A855F7" },  // Royal Violet
      { rgb: [ 16, 185, 129 ], hex: "#10B981" }   // Spring Emerald
    ]
    const pick = palette[Math.floor(Math.random() * palette.length)]
    const fromLeft = Math.random() > 0.5
    const originX = initial ? this.width * (0.12 + Math.random() * 0.76) : (fromLeft ? this.width * 0.08 : this.width * 0.92)
    const originY = initial ? this.height * (0.22 + Math.random() * 0.56) : this.height * (0.72 + Math.random() * 0.22)
    const dirX = fromLeft ? 1 : -1

    this.puffs.push({
      x: originX,
      y: originY,
      vx: dirX * (0.45 + Math.random() * 0.65),
      vy: -(0.65 + Math.random() * 0.75),
      radius: initial ? 54 + Math.random() * 40 : 18,
      maxRadius: 96 + Math.random() * 72,
      alpha: initial ? 0.16 : 0.26,
      rgb: pick.rgb,
      lobes: Array.from({ length: 5 }, () => ({
        ox: (Math.random() - 0.5) * 0.72,
        oy: (Math.random() - 0.5) * 0.72,
        scale: 0.45 + Math.random() * 0.55
      }))
    })

    // Spray fine colored gulal droplets outward for authentic thrown-powder feel
    const droplets = this.width < 640 ? 12 : 20
    for (let i = 0; i < droplets; i++) {
      const baseAngle = fromLeft ? -Math.PI * 0.25 : -Math.PI * 0.75
      const angle = baseAngle + (Math.random() - 0.5) * 1.15
      const speed = 1.6 + Math.random() * 2.8
      this.sparks.push({
        x: originX,
        y: originY,
        vx: Math.cos(angle) * speed,
        vy: Math.sin(angle) * speed,
        life: 1,
        decay: 0.012 + Math.random() * 0.01,
        size: 2.2 + Math.random() * 2.4,
        color: pick.hex,
        trail: []
      })
    }
  }

  createHoliPetal(randomY = false) {
    const colors = [ "#EC4899", "#F59E0B", "#0EA5E9", "#10B981", "#F43F5E", "#A855F7" ]
    const depth = 0.4 + Math.random() * 0.6
    return {
      kind: "holi_petal",
      x: Math.random() * this.width,
      y: randomY ? Math.random() * this.height : this.height + 16,
      depth,
      size: 5 + depth * 5,
      vx: (Math.random() - 0.5) * 0.9,
      vy: -(0.5 + depth * 0.7),
      angle: Math.random() * Math.PI * 2,
      spin: (Math.random() - 0.5) * 0.035,
      flip: Math.random() * Math.PI * 2,
      flipSpeed: 0.03 + Math.random() * 0.025,
      color: colors[Math.floor(Math.random() * colors.length)],
      alpha: 0.34 + depth * 0.35
    }
  }

  // --- New Year: Tumbling champagne confetti ribbons + 4-point starbursts ---
  createConfetti(randomY = false) {
    const colors = [ "#F5D07F", "#FEF3C7", "#E4E4E7", "#38BDF8", "#FBBF24" ]
    const depth = 0.4 + Math.random() * 0.6
    return {
      kind: "confetti",
      x: Math.random() * this.width,
      y: randomY ? Math.random() * this.height : -16,
      depth,
      width: 5 + depth * 5,
      height: 2.5 + depth * 2,
      vy: 0.7 + depth * 0.9,
      vx: (Math.random() - 0.5) * 0.45,
      angle: Math.random() * Math.PI * 2,
      spin: (Math.random() - 0.5) * 0.04,
      flip: Math.random() * Math.PI * 2,
      flipSpeed: 0.04 + Math.random() * 0.04,
      phase: Math.random() * Math.PI * 2,
      color: colors[Math.floor(Math.random() * colors.length)],
      alpha: 0.4 + depth * 0.4
    }
  }

  createStarburst() {
    const depth = 0.35 + Math.random() * 0.65
    return {
      kind: "starburst",
      x: Math.random() * this.width,
      y: Math.random() * this.height * 0.75,
      depth,
      size: 4 + depth * 6,
      phase: Math.random() * Math.PI * 2,
      speed: 0.022 + Math.random() * 0.025,
      color: Math.random() > 0.3 ? "#FDE68A" : "#FFFFFF"
    }
  }

  // --- Black Friday: Architectural metallic diamond shards ---
  createMetallicShard(randomY = false) {
    const depth = 0.35 + Math.random() * 0.65
    return {
      kind: "shard",
      x: randomY ? Math.random() * this.width : -24,
      y: Math.random() * this.height,
      depth,
      size: 5 + depth * 7,
      vx: 0.45 + depth * 0.9,
      vy: -0.15 + Math.random() * 0.3,
      angle: Math.PI / 4 + (Math.random() - 0.5) * 0.3,
      phase: Math.random() * Math.PI * 2,
      alpha: 0.14 + depth * 0.24
    }
  }

  // --- Main Render Loop ---
  loop(now) {
    const ctx = this.ctx
    ctx.clearRect(0, 0, this.width, this.height)
    const preset = this.presetValue

    // Scheduled rockets (Diwali & subtle New Year)
    if (preset === "diwali_gold" && now - this.lastLaunchAt > 1800 && this.rockets.length < 2) {
      this.launchRocket(false)
      this.lastLaunchAt = now
    } else if (preset === "new_year_midnight" && now - this.lastLaunchAt > 3600 && this.rockets.length < 1) {
      this.launchRocket(false)
      this.lastLaunchAt = now
    }

    // Scheduled Holi gulal color puffs
    if (preset === "holi_prism" && now - this.lastPuffAt > 1700 && this.puffs.length < 5) {
      this.spawnGulalPuff(false)
      this.lastPuffAt = now
    }

    this.renderPuffs(ctx)
    this.renderParticles(ctx)
    this.renderRockets(ctx)
    this.renderSparks(ctx)

    this.rafId = requestAnimationFrame((ts) => this.loop(ts))
  }

  renderPuffs(ctx) {
    for (let i = this.puffs.length - 1; i >= 0; i--) {
      const puff = this.puffs[i]
      puff.x += puff.vx
      puff.y += puff.vy
      puff.radius += (puff.maxRadius - puff.radius) * 0.014
      puff.alpha -= 0.0009

      if (puff.alpha <= 0.005) {
        this.puffs.splice(i, 1)
        continue
      }

      const [ r, g, b ] = puff.rgb
      puff.lobes.forEach((lobe) => {
        const lx = puff.x + lobe.ox * puff.radius + this.pointerX * 10
        const ly = puff.y + lobe.oy * puff.radius + this.pointerY * 6
        const lr = puff.radius * lobe.scale
        const grad = ctx.createRadialGradient(lx, ly, 0, lx, ly, lr)
        grad.addColorStop(0, `rgba(${r}, ${g}, ${b}, ${(puff.alpha * 0.85).toFixed(3)})`)
        grad.addColorStop(0.55, `rgba(${r}, ${g}, ${b}, ${(puff.alpha * 0.3).toFixed(3)})`)
        grad.addColorStop(1, `rgba(${r}, ${g}, ${b}, 0)`)
        ctx.fillStyle = grad
        ctx.beginPath()
        ctx.arc(lx, ly, lr, 0, Math.PI * 2)
        ctx.fill()
      })
    }
  }

  renderRockets(ctx) {
    for (let i = this.rockets.length - 1; i >= 0; i--) {
      const rocket = this.rockets[i]
      rocket.trail.push({ x: rocket.x, y: rocket.y })
      if (rocket.trail.length > 10) rocket.trail.shift()

      rocket.x += rocket.vx
      rocket.y += rocket.vy

      if (rocket.trail.length > 1) {
        ctx.strokeStyle = "rgba(251, 191, 36, 0.55)"
        ctx.lineWidth = 2
        ctx.beginPath()
        ctx.moveTo(rocket.trail[0].x, rocket.trail[0].y)
        rocket.trail.forEach((pt) => ctx.lineTo(pt.x, pt.y))
        ctx.stroke()
      }

      ctx.fillStyle = "#FEF08A"
      ctx.beginPath()
      ctx.arc(rocket.x, rocket.y, 2.4, 0, Math.PI * 2)
      ctx.fill()

      if (rocket.y <= rocket.targetY) {
        this.explodeFirework(rocket.x, rocket.y, rocket.colors)
        this.rockets.splice(i, 1)
      }
    }
  }

  renderSparks(ctx) {
    for (let i = this.sparks.length - 1; i >= 0; i--) {
      const s = this.sparks[i]
      s.trail.push({ x: s.x, y: s.y })
      if (s.trail.length > 5) s.trail.shift()

      s.vx *= 0.985
      s.vy = s.vy * 0.985 + 0.045
      s.x += s.vx
      s.y += s.vy
      s.life -= s.decay

      if (s.life <= 0) {
        this.sparks.splice(i, 1)
        continue
      }

      ctx.save()
      ctx.globalAlpha = Math.max(0, s.life * 0.85)
      if (s.trail.length > 1) {
        ctx.strokeStyle = s.color
        ctx.lineWidth = s.size * 0.7
        ctx.lineCap = "round"
        ctx.beginPath()
        ctx.moveTo(s.trail[0].x, s.trail[0].y)
        s.trail.forEach((pt) => ctx.lineTo(pt.x, pt.y))
        ctx.stroke()
      }
      ctx.fillStyle = s.color
      ctx.beginPath()
      ctx.arc(s.x, s.y, s.size * 0.85, 0, Math.PI * 2)
      ctx.fill()
      ctx.restore()
    }
  }

  renderParticles(ctx) {
    for (let i = 0; i < this.particles.length; i++) {
      const p = this.particles[i]
      const px = this.pointerX * 14 * (p.depth || 0.5)
      const py = this.pointerY * 8 * (p.depth || 0.5)

      if (p.kind === "snowflake") {
        p.phase += 0.015
        p.angle += p.spin
        p.y += p.vy
        p.x += p.vx + Math.sin(p.phase) * 0.35 * p.depth
        if (p.y > this.height + 24) this.particles[i] = this.createSnowflake(false)
        this.drawSnowflake(ctx, p.x + px, p.y + py, p.size, p.angle, p.alpha)
      } else if (p.kind === "holly_leaf") {
        p.phase += 0.016
        p.angle += p.spin
        p.flip += p.flipSpeed
        p.y += p.vy
        p.x += p.vx + Math.sin(p.phase) * 0.6 * p.depth
        if (p.y > this.height + 32) this.particles[i] = this.createHollyLeaf(false)
        this.drawHollyLeaf(ctx, p.x + px, p.y + py, p.size, p.angle, Math.cos(p.flip), p.hasBerry, p.alpha)
      } else if (p.kind === "diya_mote") {
        p.phase += 0.028
        p.y += p.vy
        p.x += p.vx + Math.sin(p.phase) * 0.25
        if (p.y < -18) this.particles[i] = this.createDiyaMote(false)
        this.drawDiyaFlame(ctx, p.x + px, p.y + py, p.size, p.alpha * (0.7 + Math.sin(p.phase * 2) * 0.3))
      } else if (p.kind === "holi_petal") {
        p.angle += p.spin
        p.flip += p.flipSpeed
        p.x += p.vx + Math.sin(p.flip) * 0.35
        p.y += p.vy
        if (p.y < -20) this.particles[i] = this.createHoliPetal(false)
        this.drawPetal(ctx, p.x + px, p.y + py, p.size, p.angle, Math.cos(p.flip), p.color, p.alpha)
      } else if (p.kind === "confetti") {
        p.phase += 0.02
        p.angle += p.spin
        p.flip += p.flipSpeed
        p.y += p.vy
        p.x += p.vx + Math.sin(p.phase) * 0.5
        if (p.y > this.height + 20) this.particles[i] = this.createConfetti(false)
        ctx.save()
        ctx.translate(p.x + px, p.y + py)
        ctx.rotate(p.angle)
        ctx.scale(Math.cos(p.flip) || 0.2, 1)
        ctx.globalAlpha = p.alpha
        ctx.fillStyle = p.color
        ctx.fillRect(-p.width / 2, -p.height / 2, p.width, p.height)
        ctx.restore()
      } else if (p.kind === "starburst") {
        p.phase += p.speed
        const twinkle = Math.max(0, Math.sin(p.phase))
        this.drawStarburst(ctx, p.x + px, p.y + py, p.size * (0.55 + twinkle * 0.6), p.color, twinkle * 0.72)
      } else if (p.kind === "shard") {
        p.phase += 0.02
        p.x += p.vx
        p.y += p.vy
        if (p.x > this.width + 30) this.particles[i] = this.createMetallicShard(false)
        const glint = 0.5 + 0.5 * Math.sin(p.phase)
        this.drawShard(ctx, p.x + px, p.y + py, p.size, p.angle, p.alpha * glint)
      }
    }
  }

  drawSnowflake(ctx, x, y, size, angle, alpha) {
    ctx.save()
    ctx.translate(x, y)
    ctx.rotate(angle)
    ctx.globalAlpha = alpha
    ctx.strokeStyle = "#BAE6FD"
    ctx.lineWidth = Math.max(1, size * 0.11)
    ctx.lineCap = "round"
    for (let i = 0; i < 6; i++) {
      ctx.beginPath()
      ctx.moveTo(0, 0)
      ctx.lineTo(0, -size)
      const branchY = -size * 0.6
      const branchLen = size * 0.28
      ctx.moveTo(0, branchY)
      ctx.lineTo(-branchLen, branchY - branchLen * 0.7)
      ctx.moveTo(0, branchY)
      ctx.lineTo(branchLen, branchY - branchLen * 0.7)
      ctx.stroke()
      ctx.rotate(Math.PI / 3)
    }
    ctx.restore()
  }

  drawHollyLeaf(ctx, x, y, size, angle, flipScale, hasBerry, alpha) {
    ctx.save()
    ctx.translate(x, y)
    ctx.rotate(angle)
    ctx.scale(Math.abs(flipScale) < 0.2 ? 0.2 : flipScale, 1)
    ctx.globalAlpha = alpha

    // Twin evergreen leaves
    ctx.fillStyle = "#15803D"
    ctx.beginPath()
    ctx.moveTo(0, 0)
    ctx.quadraticCurveTo(size * 0.6, -size * 0.65, size, 0)
    ctx.quadraticCurveTo(size * 0.6, size * 0.55, 0, 0)
    ctx.fill()

    ctx.fillStyle = "#166534"
    ctx.beginPath()
    ctx.moveTo(0, 0)
    ctx.quadraticCurveTo(-size * 0.55, -size * 0.55, -size * 0.9, size * 0.1)
    ctx.quadraticCurveTo(-size * 0.45, size * 0.55, 0, 0)
    ctx.fill()

    // Central leaf vein
    ctx.strokeStyle = "rgba(187, 247, 208, 0.5)"
    ctx.lineWidth = 0.9
    ctx.beginPath()
    ctx.moveTo(-size * 0.65, 0)
    ctx.lineTo(size * 0.72, 0)
    ctx.stroke()

    if (hasBerry) {
      ctx.fillStyle = "#DC2626"
      ctx.beginPath()
      ctx.arc(0, 0, Math.max(1.8, size * 0.17), 0, Math.PI * 2)
      ctx.fill()
      ctx.fillStyle = "rgba(255,255,255,0.65)"
      ctx.beginPath()
      ctx.arc(-size * 0.05, -size * 0.05, Math.max(0.7, size * 0.05), 0, Math.PI * 2)
      ctx.fill()
    }
    ctx.restore()
  }

  drawDiyaFlame(ctx, x, y, size, alpha) {
    ctx.save()
    ctx.translate(x, y)
    ctx.globalAlpha = alpha
    const grad = ctx.createRadialGradient(0, 0, 0, 0, 0, size * 1.4)
    grad.addColorStop(0, "rgba(254, 240, 138, 0.95)")
    grad.addColorStop(0.5, "rgba(245, 158, 11, 0.55)")
    grad.addColorStop(1, "rgba(245, 158, 11, 0)")
    ctx.fillStyle = grad
    ctx.beginPath()
    ctx.moveTo(0, -size * 1.3)
    ctx.quadraticCurveTo(size * 0.85, 0, 0, size * 0.75)
    ctx.quadraticCurveTo(-size * 0.85, 0, 0, -size * 1.3)
    ctx.fill()
    ctx.restore()
  }

  drawPetal(ctx, x, y, size, angle, flipScale, color, alpha) {
    ctx.save()
    ctx.translate(x, y)
    ctx.rotate(angle)
    ctx.scale(Math.abs(flipScale) < 0.2 ? 0.2 : flipScale, 1)
    ctx.globalAlpha = alpha
    ctx.fillStyle = color
    ctx.beginPath()
    ctx.moveTo(0, -size)
    ctx.bezierCurveTo(size * 0.9, -size * 0.3, size * 0.65, size * 0.8, 0, size)
    ctx.bezierCurveTo(-size * 0.65, size * 0.8, -size * 0.9, -size * 0.3, 0, -size)
    ctx.fill()
    ctx.restore()
  }

  drawStarburst(ctx, x, y, size, color, alpha) {
    ctx.save()
    ctx.translate(x, y)
    ctx.globalAlpha = alpha
    ctx.fillStyle = color
    ctx.beginPath()
    ctx.moveTo(0, -size)
    ctx.quadraticCurveTo(size * 0.16, -size * 0.16, size, 0)
    ctx.quadraticCurveTo(size * 0.16, size * 0.16, 0, size)
    ctx.quadraticCurveTo(-size * 0.16, size * 0.16, -size, 0)
    ctx.quadraticCurveTo(-size * 0.16, -size * 0.16, 0, -size)
    ctx.fill()
    ctx.restore()
  }

  drawShard(ctx, x, y, size, angle, alpha) {
    ctx.save()
    ctx.translate(x, y)
    ctx.rotate(angle)
    ctx.globalAlpha = alpha
    ctx.strokeStyle = "#E4E4E7"
    ctx.fillStyle = "rgba(255,255,255,0.22)"
    ctx.lineWidth = 0.8
    ctx.beginPath()
    ctx.moveTo(0, -size)
    ctx.lineTo(size * 0.45, 0)
    ctx.lineTo(0, size)
    ctx.lineTo(-size * 0.45, 0)
    ctx.closePath()
    ctx.fill()
    ctx.stroke()
    ctx.restore()
  }
}
