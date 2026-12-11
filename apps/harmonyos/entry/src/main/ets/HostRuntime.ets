import { common } from '@kit.AbilityKit';
import { fileIo } from '@kit.CoreFileKit';
import { zlib } from '@kit.BasicServicesKit';
import runtime from 'libhostruntime.so';

interface ModelConfig {
  asr: string;
  encoder: string;
  llm: string;
  threads: number;
}

// Lifecycle only. Microphone and text insertion remain independent of the Host.
class HostRuntime {
  private preparing: boolean = false;
  private cancelled: boolean = false;

  async start(context: common.UIAbilityContext, selfTest: boolean): Promise<number> {
    if (this.preparing || runtime.hostStatus().pid > 0) {
      throw new Error('Local Host is already starting or running.');
    }
    this.preparing = true;
    this.cancelled = false;
    try {
      const directory = context.filesDir + '/host';
      const payload = directory + '/runtime';
      if (!fileIo.accessSync(directory)) {
        fileIo.mkdirSync(directory, true);
      }
      if (fileIo.accessSync(directory + '/check.json')) {
        fileIo.unlinkSync(directory + '/check.json');
      }
      const bytes = await context.resourceManager.getRawFileContent('host-runtime.zip');
      const zip = context.cacheDir + '/host-runtime.zip';
      const file = fileIo.openSync(zip, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
      try {
        fileIo.writeSync(file.fd, bytes.buffer);
      } finally {
        fileIo.closeSync(file);
      }
      // All executable code stays in signed HAP libs, never extracted to app data.
      if (fileIo.accessSync(payload)) {
        fileIo.rmdirSync(payload);
      }
      fileIo.mkdirSync(payload, true);
      await zlib.decompressFile(zip, payload);
      fileIo.unlinkSync(zip);
      const config = directory + '/config.json';
      if (!fileIo.accessSync(config)) {
        const modelConfig: ModelConfig = {
          asr: context.filesDir + '/Qwen3-ASR-1.7B-Q8_0.gguf',
          encoder: context.filesDir + '/mmproj-Qwen3-ASR-1.7B-Q8_0.gguf',
          llm: context.filesDir + '/verified-Qwen3-4B-Instruct-2507-Q4_K_M.gguf',
          threads: 8
        };
        const settings = fileIo.openSync(config,
          fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
        try {
          fileIo.writeSync(settings.fd, JSON.stringify(modelConfig, null, 2));
        } finally {
          fileIo.closeSync(settings);
        }
      }
      if (this.cancelled) {
        throw new Error('Host startup was cancelled.');
      }
      return runtime.startHost(directory, payload, selfTest);
    } finally {
      this.preparing = false;
    }
  }

  stop(): void {
    this.cancelled = true;
    runtime.stopHost();
  }
}

export const hostRuntime: HostRuntime = new HostRuntime();
