import AVFoundation
import Foundation

/// Procedural weather ambience synthesizer using AVAudioEngine (0KB external audio assets).
/// Generates soft pink/brown noise sculpted by weather kind: gentle rain patter, soft winter breeze, or cozy wind.
public final class AmbientSoundEngine {
    private var audioEngine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private var isRunning = false

    private let lock = NSLock()
    private var targetVolume: Float = 0.25
    private var currentWeather: WeatherKind = .rain

    private var b0: Float = 0
    private var b1: Float = 0
    private var b2: Float = 0
    private var b3: Float = 0
    private var b4: Float = 0
    private var b5: Float = 0
    private var b6: Float = 0
    private var lowPassState: Float = 0
    private var lfoPhase: Float = 0

    public init() {}

    public func update(enabled: Bool, weather: WeatherKind, volume: Double) {
        lock.lock()
        self.currentWeather = weather
        self.targetVolume = Float(max(0.0, min(1.0, volume)))
        lock.unlock()

        if enabled {
            startIfNeeded()
        } else {
            stop()
        }
    }

    private func startIfNeeded() {
        guard !isRunning else { return }

        let engine = AVAudioEngine()
        let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!

        let node = AVAudioSourceNode(format: format) { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            guard let self = self else { return noErr }
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)

            self.lock.lock()
            let vol = self.targetVolume
            let weather = self.currentWeather
            self.lock.unlock()

            let cutoff: Float
            let lfoFreq: Float
            let gainScale: Float
            switch weather {
            case .rain:
                cutoff = 0.22
                lfoFreq = 0.14
                gainScale = 0.24
            case .storm:
                cutoff = 0.18
                lfoFreq = 0.19
                gainScale = 0.30
            case .snow:
                cutoff = 0.06
                lfoFreq = 0.08
                gainScale = 0.15
            case .windLeaves:
                cutoff = 0.10
                lfoFreq = 0.22
                gainScale = 0.20
            default:
                cutoff = 0.05
                lfoFreq = 0.06
                gainScale = 0.09
            }

            for frame in 0..<Int(frameCount) {
                let white = Float.random(in: -1.0...1.0)
                self.b0 = 0.99886 * self.b0 + white * 0.0555179
                self.b1 = 0.99332 * self.b1 + white * 0.0750759
                self.b2 = 0.96900 * self.b2 + white * 0.1538520
                self.b3 = 0.86650 * self.b3 + white * 0.3104856
                self.b4 = 0.55000 * self.b4 + white * 0.5329522
                self.b5 = -0.7616 * self.b5 - white * 0.0168980
                let pink = (self.b0 + self.b1 + self.b2 + self.b3 + self.b4 + self.b5 + self.b6 + white * 0.5362) * 0.06
                self.b6 = white * 0.115926

                self.lfoPhase += (2.0 * Float.pi * lfoFreq) / 44100.0
                if self.lfoPhase > 2.0 * Float.pi { self.lfoPhase -= 2.0 * Float.pi }
                let mod = 0.72 + 0.28 * sin(self.lfoPhase)

                self.lowPassState += cutoff * (pink - self.lowPassState)
                let sample = self.lowPassState * vol * gainScale * mod

                for buf in abl {
                    let ptr = buf.mData?.assumingMemoryBound(to: Float.self)
                    ptr?[frame] = sample
                }
            }
            return noErr
        }

        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)

        do {
            try engine.start()
            self.audioEngine = engine
            self.sourceNode = node
            self.isRunning = true
        } catch {
            self.isRunning = false
        }
    }

    public func stop() {
        guard isRunning else { return }
        audioEngine?.stop()
        if let node = sourceNode {
            audioEngine?.detach(node)
        }
        audioEngine = nil
        sourceNode = nil
        isRunning = false
    }
}
