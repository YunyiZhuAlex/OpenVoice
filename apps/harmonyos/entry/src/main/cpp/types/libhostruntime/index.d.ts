export interface HostStatus {
  pid: number;
  exitCode: number;
}
export const startHost: (dataDirectory: string, runtimeDirectory: string, selfTest: boolean) => number;
export const stopHost: () => void;
export const hostStatus: () => HostStatus;
