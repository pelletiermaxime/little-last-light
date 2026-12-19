<script setup lang="ts">
import type { TurretLayout } from '../../convex/runDetails'

const props = defineProps<{ layout: TurretLayout; username: string }>()
// Scale dots with the arena so even unusually large arenas remain readable.
const radius = computed(() => Math.max(7, Math.min(props.layout.width, props.layout.height) / 65))
const legend = computed(() => [
  { type: 'damage', label: 'Firstlight', color: '#9bddff' },
  { type: 'pulse', label: 'Frostbell', color: '#d3a4ff' },
  { type: 'sniper', label: 'Watchlight', color: '#fff0cc' },
  { type: 'ember', label: 'Ember Pot', color: '#ffad66' },
  { type: 'tidecaller', label: 'Tidecaller', color: '#52e0ea' },
  { type: 'stormglass', label: 'Stormglass', color: '#92baff' },
  { type: 'eclipse', label: 'Eclipse', color: '#c591ff' },
  { type: 'cindercoil', label: 'Cindercoil', color: '#ff7951' },
  { type: 'sunspire', label: 'Sunspire', color: '#ffdb77' },
  { type: undefined, label: 'Type not recorded', color: '#a3b5ba' },
].map(item => ({ ...item, count: props.layout.turrets.filter(turret => turret.type === item.type).length })).filter(item => item.count > 0))
</script>

<template>
  <figure class="turret-layout">
    <svg :viewBox="`0 0 ${layout.width} ${layout.height}`" role="img" :aria-label="`${username}'s run layout: ${layout.turrets.length} turrets`">
      <title>{{ username }}'s turret layout at run end</title>
      <desc>Top-down arena. Blue circles mark Firstlights, purple diamonds mark Frostbells, ivory squares mark Watchlight snipers, orange circles mark Ember Pots, teal circles mark Tidecallers, blue bolts mark Stormglass, violet eyes mark Eclipse, red spirals mark Cindercoil, gold suns mark Sunspire, and gray circles mark turrets whose type was not recorded. The cross marks the arena center.</desc>
      <rect width="100%" height="100%" fill="#101820" />
      <path :d="`M ${layout.width / 2} 0 V ${layout.height} M 0 ${layout.height / 2} H ${layout.width}`" stroke="#354249" stroke-dasharray="5 10" vector-effect="non-scaling-stroke" />
      <g v-for="(turret, index) in layout.turrets" :key="index" :transform="`translate(${turret.x * layout.width} ${turret.y * layout.height})`">
        <title>{{ legend.find(item => item.type === turret.type)?.label }}</title>
        <template v-if="turret.type === 'pulse'">
          <circle :r="radius * 1.85" fill="#503767" />
          <path :d="`M 0 ${-radius * 1.3} L ${radius * 1.3} 0 L 0 ${radius * 1.3} L ${-radius * 1.3} 0 Z`" fill="#d3a4ff" />
        </template>
        <template v-else-if="turret.type === 'sniper'">
          <rect :x="-radius * 1.65" :y="-radius * 1.65" :width="radius * 3.3" :height="radius * 3.3" :rx="radius * 0.25" fill="#36566f" />
          <rect :x="-radius" :y="-radius" :width="radius * 2" :height="radius * 2" fill="#fff0cc" />
        </template>
        <template v-else-if="turret.type === 'cindercoil'">
          <circle :r="radius * 1.85" fill="#5d2026" />
          <path d="M 1.35 0 A 1.35 1.35 0 1 0 0 1.35 A .9 .9 0 1 0 -.75 -.05 L 0 0" :transform="`scale(${radius})`" fill="none" stroke="#ff7951" stroke-width=".42" stroke-linecap="round" />
        </template>
        <template v-else-if="turret.type === 'sunspire'">
          <circle :r="radius * 1.85" fill="#60331d" />
          <circle :r="radius * 0.78" fill="#ffdb77" />
          <path d="M 0 -1.6 V -1 M 0 1 V 1.6 M -1.6 0 H -1 M 1 0 H 1.6" :transform="`scale(${radius}) rotate(30)`" stroke="#ffdb77" stroke-width=".32" />
        </template>
        <template v-else-if="turret.type === 'eclipse'">
          <circle :r="radius * 1.85" fill="#331957" />
          <path d="M -1.6 0 Q 0 -1.9 1.6 0 Q 0 1.9 -1.6 0" :transform="`scale(${radius})`" fill="#c591ff" />
          <ellipse :rx="radius * 0.35" :ry="radius * 0.8" fill="#1b102a" />
        </template>
        <template v-else-if="turret.type === 'stormglass'">
          <circle :r="radius * 1.85" fill="#263568" />
          <path d="M .5 -1.5 L -1 .25 H -.2 L -.55 1.5 L 1 -.25 H .2 Z" :transform="`scale(${radius})`" fill="#92baff" />
        </template>
        <template v-else-if="turret.type === 'tidecaller'">
          <circle :r="radius * 1.85" fill="#19515b" />
          <circle :r="radius" fill="#52e0ea" />
        </template>
        <template v-else-if="turret.type === 'ember'">
          <circle :r="radius * 1.85" fill="#69402c" />
          <circle :r="radius" fill="#ffad66" />
        </template>
        <template v-else>
          <circle :r="radius * 1.85" :fill="turret.type === 'damage' ? '#36566f' : '#354249'" />
          <circle :r="radius" :fill="turret.type === 'damage' ? '#9bddff' : '#a3b5ba'" />
        </template>
      </g>
    </svg>
    <figcaption>
      <span>{{ layout.turrets.length }} {{ layout.turrets.length === 1 ? 'turret' : 'turrets' }} · Positions at run end · Arena center marked</span>
      <div class="legend"><span v-for="item in legend" :key="item.label"><span class="turret-dot" :class="{ diamond: item.type === 'pulse', square: item.type === 'sniper' }" :style="{ background: item.color }" aria-hidden="true" /> {{ item.count }} {{ item.label }}</span></div>
      <template v-if="layout.upgrades"><br><span>Upgrades · Damage level {{ layout.upgrades.damage }} · Fire rate level {{ layout.upgrades.fireRate }} · Health level {{ layout.upgrades.health }}</span></template>
    </figcaption>
  </figure>
</template>

<style scoped>
.legend{display:flex;flex-wrap:wrap;gap:4px 16px}.diamond{border-radius:0!important;transform:rotate(45deg)}
.square{border-radius:0!important}
.turret-layout{margin:0;max-width:560px}.turret-layout svg{display:block;width:100%;max-height:360px;border:1px solid #354249;border-radius:8px;background:#101820}.turret-layout figcaption{margin-top:12px;color:#a3b5ba;font-size:12px;line-height:1.6}.turret-dot{display:inline-block;width:8px;height:8px;border-radius:50%;background:#9bddff;margin-right:4px}
</style>
