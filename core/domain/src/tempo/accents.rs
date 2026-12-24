//! Short musical gestures from a stereo mix folded to mono. These cues
//! describe the sound, not a transcription of individual instruments.

#[repr(C)]
#[derive(Clone, Copy, Default, Debug)]
pub struct Accent {
    pub time: f64,
    pub strength: [f32; 5],
    pub plate: u32,
}

// One 5 ms step per spectrum. Compare the rise over 20 ms to the local
// level of each band. A quiet passage can still have distinct attacks.
pub(super) fn detect(bands: &[[f64; 4]], start: f64, block: f64, output: &mut [Accent]) -> usize {
    let mut prefix = Vec::with_capacity(bands.len() + 1);
    let mut sum = [0.; 4];
    prefix.push(sum);
    for band in bands {
        for j in 0..4 {
            sum[j] += band[j];
        }
        prefix.push(sum);
    }
    let rises: Vec<[f64; 4]> = bands
        .iter()
        .enumerate()
        .map(|(i, band)| {
            let a = i.saturating_sub(300);
            let b = (i + 301).min(bands.len());
            std::array::from_fn(|j| {
                let mean = (prefix[b][j] - prefix[a][j]) / (b - a) as f64;
                let old = bands[i.saturating_sub(4)][j];
                ((band[j] - old) / (mean + 45.)).clamp(0., 3.)
            })
        })
        .collect();
    let scores: Vec<_> =
        rises.iter().map(|&[low, body, mid, high]| low + 0.65 * body + 0.8 * mid + 0.7 * high).collect();

    let mut count = 0;
    let mut last = [-100.; 5];
    let mut plate = 0;
    for (i, &score) in scores.iter().enumerate() {
        // Keep one peak in an 80 ms neighborhood, including coincident hits
        // in other bands. Resolve plateaus consistently toward the first.
        if score < 0.65
            || scores[i.saturating_sub(16)..i].iter().any(|&v| v >= score)
            || scores[i + 1..(i + 17).min(scores.len())].iter().any(|&v| v > score)
        {
            continue;
        }
        let time = start + i.saturating_sub(2) as f64 / 200.;
        let mut peak = [0f64; 4];
        for band in &rises[i.saturating_sub(3)..(i + 4).min(rises.len())] {
            for j in 0..4 {
                peak[j] = peak[j].max(band[j]);
            }
        }
        let [low, body, mid, high] = peak;
        let mut strength = [0f32; 5];
        let gain = |x: f64| (0.27 + x * 0.46).min(1.05) as f32;
        if low > 0.54 && time - last[0] >= 0.16 {
            strength[0] = gain(low);
        }
        if mid > 0.44 && high > 0.35 && time - last[1] >= 0.21 {
            strength[1] = gain((mid + high) * 0.5);
        } else if body.max(mid) > 0.62 && time - last[2] >= 0.14 {
            plate = if time - last[2] > 0.8 { 0 } else { (plate + 1) % 8 };
            strength[2] = gain(body.max(mid));
        }
        // Reserve the crown for a prominent high-frequency entrance.
        // Compare with neighboring attacks so a lead-in cannot mask it.
        if high > 0.9
            && time - last[3] >= 1.1
            && rises[i.saturating_sub(100)..(i + 101).min(rises.len())].iter().all(|band| band[3] <= high)
        {
            strength[3] = gain(high);
        }
        if body + mid > 1.0 && high < 0.55 && time - last[4] >= 0.24 {
            strength[4] = gain((body + mid) * 0.5);
        }
        if strength == [0.; 5] {
            continue;
        }
        for (j, &v) in strength.iter().enumerate() {
            if v > 0. {
                last[j] = time;
            }
        }
        // The 1.5 s tail and 50 ms attack also work on a direct seek.
        // At most one peak per 17 steps fits comfortably in 256 entries.
        if time >= block - 1.5 && time < block + 16.05 && count < output.len() {
            output[count] = Accent { time, strength, plate };
            count += 1;
        }
    }
    count
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn silence_and_sustained_tones_are_quiet() {
        let mut out = [Accent::default(); 256];
        for level in [0., 3000.] {
            assert_eq!(detect(&vec![[level; 4]; 3200], 0., 0., &mut out), 0);
        }
    }

    #[test]
    fn simultaneous_bands_and_dense_material_stay_bounded() {
        let mut bands = vec![[0.; 4]; 6400];
        for i in (10..6400).step_by(17) {
            bands[i] = [2000.; 4];
        }
        let mut out = [Accent::default(); 256];
        let n = detect(&bands, 0., 0., &mut out);
        assert!(n > 0 && n < out.len());
        assert!(out[0].strength[0] > 0. && out[0].strength[1] > 0. && out[0].strength[3] > 0.);
        assert!(out[..n].windows(2).all(|pair| pair[0].time < pair[1].time));
        assert!(out[n - 1].time < 16.05);
    }

    #[test]
    fn irregular_hits_survive_a_block_boundary() {
        let mut bands = vec![[0.; 4]; 6400];
        for (i, band) in [(3020, 0), (3067, 1), (3130, 2), (3203, 3)] {
            bands[i][band] = 2000.;
        }
        let mut a = [Accent::default(); 256];
        let mut b = a;
        assert_eq!(detect(&bands, 0., 0., &mut a), 4);
        assert_eq!(detect(&bands[1600..], 8., 16., &mut b), 4);
        for i in 0..4 {
            assert!((a[i].time - b[i].time).abs() < 1e-6);
            assert_eq!(a[i].strength, b[i].strength);
            assert_eq!(a[i].plate, b[i].plate);
        }
        assert!(a[0].strength[0] > 0. && a[1].strength[2] > 0. && a[3].strength[3] > 0.);
        assert_ne!(a[1].plate, a[2].plate);
    }
}
