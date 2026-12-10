export interface InjectionStatus {
  result: number;
  status: number;
}

export const requestInjectionAuthorization: () => number;
export const getInjectionStatus: () => InjectionStatus;
export const injectCtrlV: () => number;
