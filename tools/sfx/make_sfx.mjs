// Generate the game's retro sound effects as .wav files.
//   cd tools/sfx && npm ci && npm run build
// Edit a recipe below and run again to change a sound. Design sounds by ear at https://sfxr.me
import { mkdirSync, writeFileSync } from "node:fs";
import jsfxr from "jsfxr";

const { sfxr, Params } = jsfxr;
const SQUARE = 0, SAW = 1, SINE = 2, NOISE = 3;

const recipes = {
  jump:      { wave_type: SQUARE, p_base_freq: 0.32, p_freq_ramp: 0.22, p_env_sustain: 0.09, p_env_decay: 0.28, p_duty: 0.3, sound_vol: 0.22 },
  double_jump: { wave_type: SQUARE, p_base_freq: 0.44, p_freq_ramp: 0.28, p_env_sustain: 0.08, p_env_decay: 0.34, p_duty: 0.4, sound_vol: 0.22 },
  land:      { wave_type: NOISE, p_base_freq: 0.12, p_freq_ramp: -0.2, p_env_sustain: 0.03, p_env_decay: 0.19, sound_vol: 0.2 },
  dodge:     { wave_type: NOISE, p_base_freq: 0.5, p_freq_ramp: -0.18, p_env_attack: 0.05, p_env_sustain: 0.08, p_env_decay: 0.28, p_lpf_freq: 0.5, sound_vol: 0.18 },
  swing:     { wave_type: NOISE, p_base_freq: 0.62, p_freq_ramp: -0.3, p_env_attack: 0.03, p_env_sustain: 0.05, p_env_decay: 0.2, p_hpf_freq: 0.2, sound_vol: 0.22 },
  hit:       { wave_type: SAW, p_base_freq: 0.4, p_freq_ramp: -0.42, p_env_sustain: 0.05, p_env_punch: 0.4, p_env_decay: 0.26, sound_vol: 0.25 },
  hurt:      { wave_type: SQUARE, p_base_freq: 0.25, p_freq_ramp: -0.25, p_env_sustain: 0.1, p_env_punch: 0.3, p_env_decay: 0.39, p_duty: 0.6, sound_vol: 0.25 },
  pickup:    { wave_type: SQUARE, p_base_freq: 0.5, p_arp_mod: 0.45, p_arp_speed: 0.6, p_env_sustain: 0.07, p_env_punch: 0.4, p_env_decay: 0.5, sound_vol: 0.2 },
  power_up:  { wave_type: SINE, p_base_freq: 0.3, p_freq_ramp: 0.16, p_vib_strength: 0.3, p_vib_speed: 0.5, p_env_sustain: 0.35, p_env_decay: 0.7, sound_vol: 0.3 },
  rest:      { wave_type: SINE, p_base_freq: 0.22, p_freq_ramp: 0.05, p_env_attack: 0.2, p_env_sustain: 0.3, p_env_decay: 0.93, sound_vol: 0.3 },
  build:     { wave_type: SQUARE, p_base_freq: 0.2, p_arp_mod: 0.3, p_arp_speed: 0.5, p_env_sustain: 0.06, p_env_punch: 0.5, p_env_decay: 0.31, sound_vol: 0.22 },
  shoot:     { wave_type: SAW, p_base_freq: 0.65, p_freq_ramp: -0.34, p_env_sustain: 0.05, p_env_decay: 0.22, p_hpf_freq: 0.1, sound_vol: 0.16 },
  wave:      { wave_type: SAW, p_base_freq: 0.16, p_freq_ramp: 0.03, p_env_attack: 0.1, p_env_sustain: 0.4, p_env_decay: 0.78, p_lpf_freq: 0.4, sound_vol: 0.3 },
};

// Fixed seed: noise sounds come out the same on every run.
let seed = 1;
Math.random = () => ((seed = (seed * 48271) % 2147483647) / 2147483647);

const out = process.argv[2];
mkdirSync(out, { recursive: true });
for (const [name, recipe] of Object.entries(recipes)) {
  seed = 1;
  const p = new Params();
  Object.assign(p, recipe, { sample_rate: 44100, sample_size: 16 });
  const uri = sfxr.toWave(p).dataURI;
  writeFileSync(`${out}/${name}.wav`, Buffer.from(uri.split(",")[1], "base64"));
}
console.log(`wrote ${Object.keys(recipes).length} sounds to ${out}`);
