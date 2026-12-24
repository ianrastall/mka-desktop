//! Bounded look-ahead for a continuously changing beat grid.
mod accents;
use crate::mpv::{Engine, Event};
pub use accents::Accent;
use std::path::Path;
use std::time::{Duration, Instant};

#[derive(Clone, Copy, Debug, Default)]
#[repr(C)]
pub struct Grid {
    pub period: f64,
    pub offset: f64,
    pub transition: f64,
    pub payoff: f64,
}

fn decode(dll: &Path, path: &str, start: f64, duration: f64) -> Option<Vec<u8>> {
    if !Path::new(path).is_file() || !start.is_finite() || start < 0. || !(duration > 0. && duration.is_finite()) {
        return None;
    }
    let scratch = tempfile::tempdir().ok()?;
    let pcm = scratch.path().join("sample.pcm");
    let engine = Engine::create(dll).ok()?;
    let start = start.to_string();
    let length = duration.min(32.).to_string();
    for (name, value) in [
        ("config", "no"),
        ("load-scripts", "no"),
        ("ytdl", "no"),
        ("idle", "yes"),
        ("vid", "no"),
        ("sid", "no"),
        ("audio-display", "no"),
        ("cache", "no"),
        ("ao", "pcm"),
        ("ao-pcm-file", pcm.to_str()?),
        ("ao-pcm-waveheader", "no"),
        ("audio-format", "s16"),
        ("audio-samplerate", "8000"),
        ("audio-channels", "mono"),
        ("start", &start),
        ("length", &length),
        ("untimed", "yes"),
    ] {
        engine.set_option(name, value).ok()?;
    }
    engine.initialize().ok()?;
    engine.command_async(1, &["loadfile", path, "replace"]);
    let deadline = Instant::now() + Duration::from_secs(4);
    loop {
        if Instant::now() > deadline {
            return None;
        }
        match engine.wait_event(0.05) {
            Event::EndFile { error: 0, .. } => break,
            Event::EndFile { .. } | Event::CommandReply { error: ..=-1, .. } => return None,
            _ => {}
        }
    }
    drop(engine);
    if pcm.metadata().ok()?.len() > 540_000 {
        return None;
    }
    std::fs::read(pcm).ok()
}

// Hann-windowed spectral flux every 5 ms. Separate frequency bins keep
// snare and bass attacks visible beneath sustained guitars and vocals.
fn attacks(pcm: &[u8]) -> (Vec<f64>, Vec<[f64; 4]>) {
    use std::f64::consts::TAU;
    const N: usize = 256;
    let samples: Vec<_> = pcm.as_chunks::<2>().0.iter().map(|v| f64::from(i16::from_le_bytes(*v))).collect();
    let twiddle: [_; N] = std::array::from_fn(|i| (-TAU * i as f64 / N as f64).sin_cos());
    let mut previous = [0.; N / 2];
    let mut attacks = Vec::new();
    let mut bands = Vec::new();
    for centre in (0..samples.len()).step_by(40) {
        let mut x = [(0., 0.); N];
        for i in 0..N {
            let sample = samples.get((centre + i).wrapping_sub(N / 2)).copied().unwrap_or(0.);
            x[(i as u8).reverse_bits() as usize].0 = sample * (1. - twiddle[i].1);
        }
        let mut width = 2;
        while width <= N {
            for block in x.chunks_exact_mut(width) {
                for i in 0..width / 2 {
                    let (s, c) = twiddle[i * N / width];
                    let (a, b) = block[i];
                    let (u, v) = block[i + width / 2];
                    let (r, j) = (u * c - v * s, u * s + v * c);
                    block[i] = (a + r, b + j);
                    block[i + width / 2] = (a - r, b - j);
                }
            }
            width *= 2;
        }
        let mut flux = 0.;
        let mut energy = [0.; 4];
        for (i, prev) in previous.iter_mut().enumerate().skip(1) {
            let (a, b) = x[i];
            let power = a * a + b * b;
            let level = (1. + power.sqrt() / 2000.).ln();
            // Use the same transform for low, low-mid, mid and upper attacks.
            let band = match i {
                1..=4 => 0,
                5..=13 => 1,
                14..=55 => 2,
                _ => 3,
            };
            energy[band] += power;
            flux += (level - *prev).max(0.);
            *prev = level;
        }
        attacks.push(flux);
        bands.push(energy.map(|v| v.sqrt() / 256.));
    }
    (attacks, bands)
}

fn peaks(attacks: &[f64]) -> Vec<(f64, f64)> {
    let mut peaks = Vec::new();
    for i in 0..attacks.len() {
        let local = &attacks[i.saturating_sub(40)..(i + 41).min(attacks.len())];
        let floor = local.iter().sum::<f64>() / local.len() as f64;
        let height = attacks[i] - 1.35 * floor;
        if height > 0.55 && attacks[i.saturating_sub(8)..(i + 9).min(attacks.len())].iter().all(|&v| v <= attacks[i]) {
            peaks.push(((i + 1) as f64, height));
        }
    }

    peaks
}

fn estimate(attacks: &[f64]) -> Option<Grid> {
    if attacks.len() < 900 {
        return None;
    }
    let peaks = peaks(attacks);
    if peaks.len() < 7 {
        return None;
    }
    // Score repeated inter-onset intervals across several beats, then
    // refine tempo and phase together over the entire sample.
    let mut hist = [0.; 720];
    for (i, &(t, w)) in peaks.iter().enumerate() {
        for &(next, weight) in &peaks[i + 1..] {
            let lag = (next - t) as usize;
            if lag >= hist.len() {
                break;
            }
            hist[lag] += w * weight;
        }
    }
    let score = |lag: usize| {
        let mut total = 0.;
        for (h, w) in [(1, 1.), (2, 0.62), (3, 0.4), (4, 0.32)] {
            for d in 0..=8 {
                let j = lag * h;
                let v = if d == 0 { hist[j] } else { hist[j - d] + hist[j + d] };
                total += v * w * (1. - d as f64 / 9.);
            }
        }
        total * (1. - 0.12 * ((lag as f64 / 100.).ln()).abs())
    };
    let best = (67..=171).max_by(|&a, &b| score(a).total_cmp(&score(b)))?;
    // Prefer the faster of two nearly tied octaves only when there are
    // attacks between beats. A plain slow click must stay at its own rate.
    let best = if best >= 134 {
        let half = (best / 2..=best.div_ceil(2)).max_by(|&a, &b| score(a).total_cmp(&score(b)))?;
        if score(half) > 0.68 * score(best) { half } else { best }
    } else {
        best
    };
    let bpm = 12000. / best as f64;
    let mut strongest = 0.;
    let mut grid = None;
    for step in -120..=120 {
        let candidate = (bpm * 50.).round() / 50. + f64::from(step) * 0.02;
        let period = 12000. / candidate;
        let mut phase = [0.; 100];
        for &(t, w) in &peaks {
            let i = ((t / period).fract() * 100.).round() as usize;
            phase[i % 100] += w;
        }
        for i in 0..100 {
            let sum = (0_usize..=12).map(|d| phase[(i + 94 + d) % 100] * (7 - d.abs_diff(6)) as f64).sum::<f64>();
            if sum > strongest {
                strongest = sum;
                grid = Some(Grid {
                    period: period / 200.,
                    offset: period / 200. * i as f64 / 100.,
                    transition: 0.,
                    payoff: 0.,
                });
            }
        }
    }
    // Reject featureless or irregular material. A uniform phase histogram
    // would place 7% of its weighted energy in this triangular window.
    (strongest > 7. * 0.185 * peaks.iter().map(|p| p.1).sum::<f64>()).then_some(grid?)
}

// One batch covers sixteen seconds of playback. Read a little either
// side so block boundaries use exactly the same evidence as their neighbors.
pub const SLOTS: usize = 8;

#[repr(C)]
pub struct Analysis {
    pub grids: [Grid; SLOTS],
    pub accents: [Accent; 256],
    pub count: usize,
}

impl Default for Analysis {
    fn default() -> Self {
        Self { grids: [Grid::default(); SLOTS], accents: [Accent::default(); 256], count: 0 }
    }
}

pub fn probe(dll: &Path, path: &str, chapter: f64, duration: f64, block: f64) -> Option<Analysis> {
    if !(block >= 0. && block < duration && chapter >= 0.) {
        return None;
    }
    let start = (block - 8.).max(0.);
    let end = (block + 24.).min(duration);
    let pcm = decode(dll, path, chapter + start, end - start)?;
    let (flux, bands) = attacks(&pcm);
    let mut grids = timeline(&flux, block - start, start);
    for (at, _) in returns(&pcm) {
        let time = start + at;
        if time >= block
            && let Some(slot) = grids.get_mut(((time - block) / 2.) as usize)
        {
            slot.payoff = time;
        }
    }
    let mut result = Analysis { grids, ..Analysis::default() };
    result.count = accents::detect(&bands, start, block, &mut result.accents);
    Some(result)
}

// Track changes in sustained power independently of beat accents. A loud
// snare followed by silence must not count as a musical return.
fn returns(pcm: &[u8]) -> Vec<(f64, f64)> {
    let power: Vec<_> = pcm
        .as_chunks::<800>()
        .0
        .iter()
        .map(|frame| {
            frame.as_chunks::<2>().0.iter().map(|b| f64::from(i16::from_le_bytes(*b)).powi(2)).sum::<f64>() / 400.
        })
        .collect();
    let mut result = vec![];
    let mean = |x: &[f64]| x.iter().sum::<f64>() / x.len() as f64;
    let mut last = 0;
    for i in 92..power.len().saturating_sub(24) {
        let after = mean(&power[i..i + 24]);
        if i < last + 40
            || after < 160_000.
            || power[i] < after * 0.42
            || mean(&power[i..i + 4]) < after * 0.56
            || mean(&power[i + 8..i + 16]) < after * 0.28
            || mean(&power[i + 16..i + 24]) < after * 0.28
        {
            continue;
        }
        let mut score = 0f64;
        for span in [12, 20, 32, 48, 60] {
            let low = mean(&power[i - span..i]) + 400.;
            let before = mean(&power[i - span - 32..i - span]);
            if low * 1.95 > before || low * 2.7 > after || mean(&power[i - 5..i]) > after * 0.32 {
                continue;
            }
            score =
                score.max((after / low).min(60.).sqrt() * (before / low).min(20.).sqrt() * (span as f64 / 16.).sqrt());
        }
        if score > 0. {
            last = i;
            result.push((i as f64 * 0.05, score));
        }
    }
    result
}

/// Search a bounded range around the next landing, overlapping the reads
/// so an edit boundary cannot hide a dropout. Times are album-relative.
pub fn landing(dll: &Path, path: &str, from: f64, to: f64) -> Option<f64> {
    if !(from >= 5. && to > from && to - from <= 96.) {
        return None;
    }
    let mut best = (0., 0.);
    let mut cursor = from;
    for _ in 0..4 {
        let origin = cursor - 5.;
        let pcm = decode(dll, path, origin, (to - origin + 1.5).min(32.))?;
        for (t, score) in returns(&pcm) {
            let position = origin + t;
            if position >= from && position <= to && score > best.1 {
                best = (position, score);
            }
        }
        cursor += 25.;
        if cursor >= to {
            break;
        }
    }
    (best.1 >= 5.).then_some(best.0)
}

// Look for the landing of a short fill, not isolated accents or a loud
// ostinato. Strength is relative to neighboring attacks, never PCM gain.
fn transition(hits: &[(f64, f64)], grid: Grid, at: f64, origin: f64) -> f64 {
    let mut strengths: Vec<_> = hits.iter().filter(|(t, _)| (t / 200. - at - 1.).abs() <= 6.).map(|p| p.1).collect();
    if strengths.len() < 12 {
        return 0.;
    }
    strengths.sort_unstable_by(f64::total_cmp);
    let peak = strengths[strengths.len() - 1];
    let strong = strengths[strengths.len() * 80 / 100].clamp(peak * 0.40, peak * 0.74);
    if peak < 4. || peak < strengths[strengths.len() / 2] * 1.65 {
        return 0.;
    }
    let mut best = (0., 0.);
    for (i, &(end, power)) in hits.iter().enumerate() {
        let t = end / 200.;
        if t < at || t >= at + 2. || power < strong {
            continue;
        }
        // Fills often break the beat grid. Favor a landing near the
        // beat, but allow an especially strong cluster during a meter change.
        let period = if grid.period > 0. { grid.period } else { 0.5 };
        let phase = (origin + t - grid.offset) / period;
        let on_beat = grid.period > 0. && (phase - phase.round()).abs() < 0.22;
        let mut group = vec![end];
        let mut max = power;
        for &(time, value) in hits[..i].iter().rev() {
            if end - time > 180. {
                break;
            }
            if value >= strong && group.last().unwrap() - time >= 13. {
                group.push(time);
                max = max.max(value);
            }
        }
        if group.len() < 3 || max < (if on_beat { 0.82 } else { 0.93 }) * peak {
            continue;
        }
        let gaps: Vec<_> = group.windows(2).map(|p| p[0] - p[1]).collect();
        let min_gap = gaps.iter().copied().fold(f64::INFINITY, f64::min);
        let max_gap = gaps.iter().copied().fold(0., f64::max);
        if min_gap > period * 142. || max_gap < 1.22 * min_gap {
            continue;
        }
        // Veto recurring figures with the same attacks one or two bars back.
        let repeats = [4., 8.].iter().any(|beats| {
            let shift = period * 200. * beats;
            group.iter().all(|time| hits[..i].iter().any(|&(x, v)| v >= strong * 0.8 && (x + shift - time).abs() < 8.))
        });
        let score = power * group.len() as f64 * if on_beat { 1.25 } else { 1. };
        if !repeats && score > best.0 {
            best = (score, origin + t);
        }
    }
    best.1
}

fn timeline(flux: &[f64], local: f64, start: f64) -> [Grid; SLOTS] {
    let mut raw = [Grid::default(); SLOTS + 2];
    for (i, g) in raw.iter_mut().enumerate() {
        let center = (local + i as f64 * 2. - 1.).clamp(5., (flux.len() as f64 / 200. - 5.).max(5.));
        let a = ((center - 5.).max(0.) * 200.) as usize;
        let b = (((center + 5.).max(0.) * 200.) as usize).min(flux.len());
        if let Some(mut grid) = flux.get(a..b).and_then(estimate) {
            grid.offset += start + a as f64 / 200.;
            *g = grid;
        }
    }
    // Require corroboration for a change of pace. A single stray fill,
    // ambiguous half-time reading or quiet window should not reset the road.
    let hits = peaks(flux);
    std::array::from_fn(|i| {
        let [prev, now, next] = [raw[i], raw[i + 1], raw[i + 2]];
        let close = |a: Grid, b: Grid| a.period > 0. && (a.period - b.period).abs() < 0.07 * a.period;
        let mut grid = if close(now, prev) || close(now, next) {
            now
        } else if close(prev, next) {
            prev
        } else if flux.len() < 2000 {
            now
        } else {
            Grid::default()
        };
        grid.transition = transition(&hits, grid, local + i as f64 * 2., start);
        grid
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    fn clicks(bpm: f64) -> Vec<u8> {
        (0..8000 * 25)
            .flat_map(|i| {
                let t = (i as f64 / 8000. - 0.145).rem_euclid(60. / bpm);
                let sample = (t * 2180.).cos() * (-t * 50.).exp() * 19000.;
                (sample as i16).to_le_bytes()
            })
            .collect()
    }
    #[test]
    fn stable_tempo_and_phase() {
        for bpm in [78., 96., 120., 127.5, 156.] {
            let grid = estimate(&attacks(&clicks(bpm)).0).unwrap();
            assert!((60. / grid.period - bpm).abs() < 0.1, "{bpm} {grid:?}");
            assert!((grid.offset - 0.145).abs() < 0.015, "{bpm} {grid:?}");
        }
        assert!(estimate(&[0.; 2000]).is_none());
    }
    #[test]
    fn steady_beats_are_not_fills() {
        let grid = Grid { period: 0.5, offset: 0., transition: 0., payoff: 0. };
        let mut hits: Vec<_> = (0..24).map(|i| (f64::from(i) * 100., if i % 4 == 0 { 12. } else { 3. })).collect();
        assert_eq!(transition(&hits, grid, 6., 0.), 0.);
        hits.extend([(1070., 10.), (1110., 11.), (1150., 12.)]);
        hits.sort_by(|a, b| a.0.total_cmp(&b.0));
        assert_eq!(transition(&hits, grid, 6., 0.), 6.);
        hits.extend([(670., 10.), (710., 11.), (750., 12.)]);
        hits.sort_by(|a, b| a.0.total_cmp(&b.0));
        assert_eq!(transition(&hits, grid, 6., 0.), 0.);
        for block in timeline(&attacks(&clicks(120.)).0, 0., 0.) {
            assert_eq!(block.transition, 0.);
        }
    }

    #[test]
    fn dropout_requires_a_sustained_return() {
        let mut pcm = vec![4000i16; 80000];
        let detect = |s: &[i16]| returns(&s.iter().flat_map(|n| n.to_le_bytes()).collect::<Vec<_>>());
        assert!(detect(&pcm).is_empty());
        pcm[32000..48000].fill(100);
        assert_eq!(detect(&pcm)[0].0, 6.);
        pcm[48400..].fill(100);
        assert!(detect(&pcm).is_empty());
        assert!(returns(&clicks(120.)).is_empty());
    }

    #[test]
    fn chapter_decode() {
        let Some(dll) = std::env::var_os("MP_TEST_ENGINE") else { return };
        let scratch = tempfile::tempdir().unwrap();
        let path = scratch.path().join("track.wav");
        let mut sound = clicks(96.);
        sound.extend(clicks(135.));
        let length = sound.len() as u32;
        let mut wave = b"RIFF".to_vec();
        wave.extend((length + 36).to_le_bytes());
        wave.extend(b"WAVEfmt ");
        for field in [16_u32, 65537, 8000, 16000, 1048578] {
            wave.extend(field.to_le_bytes());
        }
        wave.extend(b"data");
        wave.extend(length.to_le_bytes());
        wave.extend(sound);
        std::fs::write(&path, wave).unwrap();
        let load = |at| probe(Path::new(&dll), path.to_str().unwrap(), 0., 50., at).unwrap().grids;
        let a = load(0.);
        let b = load(16.);
        let c = load(32.);
        for g in [a[1], a[7], b[0], b[2]] {
            assert!((60. / g.period - 96.).abs() < 0.15, "{g:?}");
        }
        for g in [b[6], b[7], c[0], c[5]] {
            assert!((60. / g.period - 135.).abs() < 0.15, "{g:?}");
        }
        let short = probe(Path::new(&dll), path.to_str().unwrap(), 25., 2., 0.).unwrap();
        assert!(short.count > 0);
        assert!(short.grids.iter().all(|g| g.period == 0.));
        assert!(short.accents[..short.count].iter().all(|a| a.time >= 0. && a.time < 2.));
        let grid = probe(Path::new(&dll), path.to_str().unwrap(), 25., 25., 0.).unwrap().grids[0];
        assert!((60. / grid.period - 135.).abs() < 0.1, "{grid:?}");
        assert!((grid.offset - 0.145).abs() < 0.015, "{grid:?}");
    }
}
