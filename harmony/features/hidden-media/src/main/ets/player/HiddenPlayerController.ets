import { media } from '@kit.MediaKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { fileIo as fs } from '@kit.CoreFileKit';

export interface PlayerCallbacks {
  onState: (state: string) => void;
  onTime: (ms: number) => void;
  onDuration: (ms: number) => void;
  onError: (code: number, message: string) => void;
  onCompleted: () => void;
  onBuffering: (start: boolean) => void;
}

/** Speed options exposed by AVPlayer (PlaybackSpeed). */
export interface SpeedOption {
  label: string;
  value: number;
}

export const SPEED_OPTIONS: SpeedOption[] = [
  { label: '0.5x', value: 0.5 },
  { label: '0.75x', value: 0.75 },
  { label: '1.0x', value: 1.0 },
  { label: '1.25x', value: 1.25 },
  { label: '1.5x', value: 1.5 },
  { label: '1.75x', value: 1.75 },
  { label: '2.0x', value: 2.0 },
];

function toPlaybackSpeed(speed: number): media.PlaybackSpeed {
  if (canIUse('SystemCapability.Multimedia.Media.VideoPlayer')) {
    if (speed <= 0.6) {
      // @SuppressWarnings syscap
      return media.PlaybackSpeed.SPEED_FORWARD_0_50_X;
    }
    if (speed <= 0.85) {
      // @SuppressWarnings syscap
      return media.PlaybackSpeed.SPEED_FORWARD_0_75_X;
    }
    if (speed <= 1.1) {
      // @SuppressWarnings syscap
      return media.PlaybackSpeed.SPEED_FORWARD_1_00_X;
    }
    if (speed <= 1.35) {
      // @SuppressWarnings syscap
      return media.PlaybackSpeed.SPEED_FORWARD_1_25_X;
    }
    if (speed <= 1.6) {
      // @SuppressWarnings syscap
      return media.PlaybackSpeed.SPEED_FORWARD_1_50_X;
    }
    if (speed <= 1.85) {
      // @SuppressWarnings syscap
      return media.PlaybackSpeed.SPEED_FORWARD_1_75_X;
    }
    // @SuppressWarnings syscap
    return media.PlaybackSpeed.SPEED_FORWARD_2_00_X;
  }
  return 1.0 as media.PlaybackSpeed;
}

/**
 * HarmonyOS AVPlayer wrapper for the hidden media extension.
 * Supports local files and user-provided authorized online URLs; never performs any scraping.
 */
export class HiddenPlayerController {
  private player: media.AVPlayer | undefined = undefined;
  private callbacks: PlayerCallbacks;
  private surfaceId: string = '';
  private pendingUrl: string = '';
  private pendingSeekMs: number = 0;
  private subtitleFd: number = -1;
  private currentSpeed: number = 1.0;
  private currentVolume: number = 1.0;
  private released: boolean = false;

  constructor(callbacks: PlayerCallbacks) {
    this.callbacks = callbacks;
  }

  async init(surfaceId: string): Promise<void> {
    if (this.released) {
      return;
    }
    this.surfaceId = surfaceId;
    if (this.player !== undefined) {
      try {
        this.player.surfaceId = surfaceId;
      } catch (e) {
      }
      return;
    }
    let player: media.AVPlayer;
    if (canIUse('SystemCapability.Multimedia.Media.AVPlayer')) {
      try {
        // @SuppressWarnings syscap
        player = await media.createAVPlayer();
      } catch (err) {
        const e = err as BusinessError;
        this.callbacks.onError(e.code, e.message);
        return;
      }
    } else {
      this.callbacks.onError(-1, 'AVPlayer is not supported on this device');
      return;
    }
    this.player = player;
    player.on('stateChange', (state: string) => {
      this.callbacks.onState(state);
      if (state === 'initialized') {
        player.prepare().catch((err: BusinessError) => {
          this.callbacks.onError(err.code, err.message);
        });
      } else if (state === 'prepared') {
        try {
          player.setSpeed(toPlaybackSpeed(this.currentSpeed));
        } catch (e) {
        }
        try {
          player.setVolume(this.currentVolume);
        } catch (e) {
        }
        if (this.pendingSeekMs > 0) {
          try {
            if (canIUse('SystemCapability.Multimedia.Media.Core')) {
              // @SuppressWarnings syscap
              player.seek(Math.floor(this.pendingSeekMs), media.SeekMode.SEEK_CLOSEST);
            }
          } catch (e) {
          }
          this.pendingSeekMs = 0;
        }
      } else if (state === 'completed') {
        this.callbacks.onCompleted();
      }
    });
    player.on('timeUpdate', (time: number) => {
      this.callbacks.onTime(time);
    });
    player.on('durationUpdate', (duration: number) => {
      this.callbacks.onDuration(duration);
    });
    player.on('error', (err: BusinessError) => {
      this.callbacks.onError(err.code, err.message);
    });
    try {
      if (this.surfaceId.length > 0) {
        player.surfaceId = this.surfaceId;
      }
      if (this.pendingUrl.length > 0) {
        const url = this.pendingUrl;
        this.pendingUrl = '';
        player.url = url;
      }
    } catch (err) {
      const e = err as BusinessError;
      this.callbacks.onError(e.code, e.message);
    }
  }

  /** Open a media URL. If the player is not initialized yet the URL is queued. */
  async open(url: string, startMs: number): Promise<void> {
    this.pendingSeekMs = Math.max(0, startMs);
    if (this.player === undefined) {
      this.pendingUrl = url;
      return;
    }
    try {
      const state = this.player.state;
      if (state !== 'idle') {
        await this.player.reset();
      }
      this.player.url = url;
    } catch (err) {
      const e = err as BusinessError;
      this.callbacks.onError(e.code, e.message);
    }
  }

  async play(): Promise<void> {
    if (this.player !== undefined && (this.player.state === 'prepared' || this.player.state === 'paused' || this.player.state === 'completed')) {
      try {
        await this.player.play();
      } catch (err) {
        const e = err as BusinessError;
        this.callbacks.onError(e.code, e.message);
      }
    }
  }

  async pause(): Promise<void> {
    if (this.player !== undefined && this.player.state === 'playing') {
      try {
        await this.player.pause();
      } catch (err) {
        const e = err as BusinessError;
        this.callbacks.onError(e.code, e.message);
      }
    }
  }

  async togglePlay(): Promise<void> {
    if (this.player === undefined) {
      return;
    }
    if (this.player.state === 'playing') {
      await this.pause();
    } else if (this.player.state === 'paused' || this.player.state === 'prepared' || this.player.state === 'completed') {
      await this.play();
    }
  }

  async seekTo(ms: number): Promise<void> {
    const target = Math.max(0, Math.floor(ms));
    if (this.player === undefined) {
      this.pendingSeekMs = target;
      return;
    }
    if (this.player.state === 'prepared' || this.player.state === 'playing' || this.player.state === 'paused' || this.player.state === 'completed') {
      if (canIUse('SystemCapability.Multimedia.Media.Core')) {
        // @SuppressWarnings syscap
        await this.player.seek(target, media.SeekMode.SEEK_CLOSEST);
      }
    } else {
      this.pendingSeekMs = target;
    }
  }

  async setSpeed(speed: number): Promise<void> {
    this.currentSpeed = speed;
    if (this.player !== undefined && this.player.state !== 'idle' && this.player.state !== 'initialized' && this.player.state !== 'released') {
      try {
        this.player.setSpeed(toPlaybackSpeed(speed));
      } catch (e) {
      }
    }
  }

  async setVolume(volume: number): Promise<void> {
    this.currentVolume = Math.max(0, Math.min(1, volume));
    if (this.player !== undefined && this.player.state !== 'idle' && this.player.state !== 'released') {
      await this.player.setVolume(this.currentVolume);
    }
  }

  /** Attach an external subtitle file (SRT/WebVTT) when the runtime supports it. */
  async attachSubtitle(path: string): Promise<boolean> {
    if (this.player === undefined || this.player.state === 'idle' || this.player.state === 'released') {
      return false;
    }
    try {
      const stat = fs.statSync(path);
      const file = fs.openSync(path, fs.OpenMode.READ_ONLY);
      this.subtitleFd = file.fd;
      // addSubtitleFromFd 在支持字幕的 AVPlayer 版本上可用；不支持的版本在编译或运行期回退。
      if (typeof this.player.addSubtitleFromFd === 'function') {
        await this.player.addSubtitleFromFd(file.fd, 0, stat.size);
        return true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  currentState(): string {
    return this.player !== undefined ? this.player.state : 'released';
  }

  async release(): Promise<void> {
    this.released = true;
    if (this.subtitleFd >= 0) {
      try {
        fs.closeSync(this.subtitleFd);
      } catch (e) {
      }
      this.subtitleFd = -1;
    }
    if (this.player !== undefined) {
      try {
        await this.player.release();
      } catch (e) {
      }
      this.player = undefined;
    }
  }
}
