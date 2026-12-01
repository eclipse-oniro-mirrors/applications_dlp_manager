/*
 * Copyright (c) 2026 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

import common from '@ohos.app.ability.common';
import Want from '@ohos.app.ability.Want';
import rpc from '@ohos.rpc';
import Constants from '../../common/constants/constant';
import { HiLog } from '../../common/base/HiLog';
import { PrivacyResultCallbackStub } from './PrivacyResultCallbackStub';

const TAG = 'PrivacyCheckProxy';

const CONNECT_TIMEOUT_MS: number = 60 * 1000;
const UI_WAIT_TIMEOUT_MS: number = 180 * 1000;

export interface LoginDialogStrings {
  title: string;
  action: string;
  content: string;
}

export interface RegionCheckResult {
  supported: boolean;
  area: string;
}

export const EMPTY_LOGIN_STRINGS: LoginDialogStrings = { title: '', action: '', content: '' };

const REGION_UNSUPPORTED: RegionCheckResult = { supported: false, area: '' };


/*
 * 0表示同意/非海外，1表示拒绝，2表示超时
 * 优先查询本地preferences的缓存，未同意时调用proxy
 * */
export class PrivacyCheckProxy {
  static check(context: common.ServiceExtensionContext): Promise<number> {
    return PrivacyCheckProxy.executeWithConnection<number>(context,
      (remote: rpc.IRemoteObject, finish: (result: number) => void) => {
        PrivacyCheckProxy.sendRequest(remote, finish);
      },
      CONNECT_TIMEOUT_MS, Constants.PRIVACY_RESULT_TIMEOUT, 'check');
  }

  private static executeWithConnection<T>(context: common.ServiceExtensionContext,
    requestFn: (remote: rpc.IRemoteObject, finish: (result: T) => void) => void,
    timeoutMs: number, defaultResult: T, scene: string): Promise<T> {
    return new Promise<T>((resolve) => {
      let settled = false;
      let connectionId: number | undefined;
      let timer: number = -1;
      const finish = (result: T): void => {
        if (settled) {
          return;
        }
        settled = true;
        if (timer !== -1) {
          clearTimeout(timer);
        }
        if (connectionId !== undefined) {
          try {
            context.disconnectServiceExtensionAbility(connectionId);
          } catch (error) {
            HiLog.wrapError(TAG, error, `${scene} disconnectServiceExtensionAbility failed.`);
          }
        }
        resolve(result);
      };

      timer = setTimeout(() => {
        HiLog.error(TAG, `${scene} timeout.`);
        finish(defaultResult);
      }, timeoutMs);

      try {
        connectionId = context.connectServiceExtensionAbility(PrivacyCheckProxy.buildWant(),
          PrivacyCheckProxy.buildConnectOptions(scene, requestFn, finish, defaultResult));
      } catch (error) {
        HiLog.wrapError(TAG, error, `${scene} connect failed.`);
        finish(defaultResult);
      }
    });
  }

  private static buildWant(): Want {
    return {
      bundleName: Constants.DLP_CREDMGR_BUNDLE_NAME,
      abilityName: Constants.DLP_CREDMGR_PRIVACY_CHECK_ABILITY_NAME
    };
  }

  private static buildConnectOptions<T>(scene: string,
    requestFn: (remote: rpc.IRemoteObject, finish: (result: T) => void) => void,
    finish: (result: T) => void, defaultResult: T): common.ConnectOptions {
    return {
      onConnect: (elementName, remote) => {
        HiLog.info(TAG, `${scene} onConnect success.`);
        requestFn(remote, finish);
      },
      onDisconnect: () => {
        HiLog.info(TAG, `${scene} onDisconnect.`);
        finish(defaultResult);
      },
      onFailed: (code) => {
        HiLog.error(TAG, `${scene} onFailed code=${code}.`);
        finish(defaultResult);
      }
    };
  }

  private static sendRequest(remote: rpc.IRemoteObject, finish: (result: number) => void): void {
    const data = rpc.MessageSequence.create();
    const reply = rpc.MessageSequence.create();
    const option = new rpc.MessageOption();
    try {
      data.writeInterfaceToken(Constants.DLP_CREDMGR_PRIVACY_CHECK_INTERFACE_TOKEN);
      remote.sendMessageRequest(Constants.COMMAND_CHECK_PRIVACY_STATEMENT, data, reply, option)
        .then((result) => {
          if (result.errCode !== 0) {
            HiLog.error(TAG, `sendMessageRequest errCode=${result.errCode}}.`);
            finish(Constants.PRIVACY_RESULT_TIMEOUT);
            return;
          }
          const interfaceResult = reply.readInt();
          if (interfaceResult !== Constants.INTERFACE_SUCCESS) {
            HiLog.error(TAG, `interface error=${interfaceResult}.`);
            finish(Constants.PRIVACY_RESULT_TIMEOUT);
            return;
          }
          const privacyResult = reply.readInt();
          HiLog.info(TAG, `privacyResult=${privacyResult}.`);
          finish(privacyResult);
        })
        .catch((error: Error) => {
          HiLog.wrapError(TAG, error, 'sendRequest exceptions.');
          finish(Constants.PRIVACY_RESULT_TIMEOUT);
        })
        .finally(() => {
          data.reclaim();
          reply.reclaim();
        });
    } catch (error) {
      HiLog.wrapError(TAG, error, 'sendRequest exception.');
      data.reclaim();
      reply.reclaim();
      finish(Constants.PRIVACY_RESULT_TIMEOUT);
    }
  }

  static getLoginDialogStrings(context: common.ServiceExtensionContext):
    Promise<LoginDialogStrings> {
    return PrivacyCheckProxy.executeWithConnection<LoginDialogStrings>(context,
      (remote: rpc.IRemoteObject, finish: (result: LoginDialogStrings) => void) => {
        PrivacyCheckProxy.sendLoginStringsRequest(remote, finish, EMPTY_LOGIN_STRINGS);
      },
      CONNECT_TIMEOUT_MS, EMPTY_LOGIN_STRINGS, 'getLoginDialogStrings');
  }

  private static sendLoginStringsRequest(remote: rpc.IRemoteObject,
    finish: (result: LoginDialogStrings) => void,
    empty: LoginDialogStrings): void {
    const data = rpc.MessageSequence.create();
    const reply = rpc.MessageSequence.create();
    const option = new rpc.MessageOption();
    try {
      data.writeInterfaceToken(Constants.DLP_CREDMGR_PRIVACY_CHECK_INTERFACE_TOKEN);
      remote.sendMessageRequest(Constants.COMMAND_GET_LOGIN_DIALOG_STRINGS, data, reply, option)
        .then((result) => {
          if (result.errCode !== 0) {
            HiLog.error(TAG, `login strings errCode=${result.errCode}}.`);
            finish(empty);
            return;
          }
          const interfaceResult = reply.readInt();
          if (interfaceResult !== Constants.INTERFACE_SUCCESS) {
            HiLog.error(TAG, `login strings interface error=${interfaceResult}.`);
            finish(empty);
            return;
          }
          const title = reply.readString();
          const action = reply.readString();
          const content = reply.readString();
          const strings: LoginDialogStrings = { title, action, content };
          finish(strings);
        })
        .catch((error: Error) => {
          HiLog.wrapError(TAG, error, 'login strings exception.');
          finish(empty);
        })
        .finally(() => {
          data.reclaim();
          reply.reclaim();
        });
    } catch (error) {
      HiLog.wrapError(TAG, error, 'login strings send exception.');
      data.reclaim();
      reply.reclaim();
      finish(empty);
    }
  }

  /*
   * 通知 dlpcredmgr 用户已同意
   * */
  static agreePrivacyStatement(context: common.ServiceExtensionContext): Promise<boolean> {
    return PrivacyCheckProxy.executeWithConnection<boolean>(context,
      (remote: rpc.IRemoteObject, finish: (result: boolean) => void) => {
        PrivacyCheckProxy.sendAgreeRequest(remote, finish);
      },
      CONNECT_TIMEOUT_MS, false, 'agreePrivacyStatement');
  }

  private static sendAgreeRequest(remote: rpc.IRemoteObject, finish: (ok: boolean) => void): void {
    const data = rpc.MessageSequence.create();
    const reply = rpc.MessageSequence.create();
    const option = new rpc.MessageOption();
    try {
      data.writeInterfaceToken(Constants.DLP_CREDMGR_PRIVACY_CHECK_INTERFACE_TOKEN);
      remote.sendMessageRequest(Constants.COMMAND_AGREE_PRIVACY_STATEMENT, data, reply, option)
        .then((result) => {
          if (result.errCode !== 0) {
            HiLog.error(TAG, `agree errCode=${result.errCode}}.`);
            finish(false);
            return;
          }
          const interfaceResult = reply.readInt();
          if (interfaceResult !== Constants.INTERFACE_SUCCESS) {
            HiLog.error(TAG, `agree interface error=${interfaceResult}.`);
            finish(false);
            return;
          }
          HiLog.info(TAG, 'agree saved by SEA.');
          finish(true);
        })
        .catch((error: Error) => {
          HiLog.wrapError(TAG, error, 'agree exception.');
          finish(false);
        })
        .finally(() => {
          data.reclaim();
          reply.reclaim();
        });
    } catch (error) {
      HiLog.wrapError(TAG, error, 'agree send exception.');
      data.reclaim();
      reply.reclaim();
      finish(false);
    }
  }

  /*
   * 拉起 UEA 并通过 IPC 回调等待用户操作结果（替代轮询）。
   * */
  static requestWithCallback(context: common.ServiceExtensionContext,
    timeoutMs: number = UI_WAIT_TIMEOUT_MS,
    onRegistered?: (ok: boolean) => void): Promise<number> {
    return PrivacyCheckProxy.executeWithConnection<number>(context,
      (remote: rpc.IRemoteObject, finish: (result: number) => void) => {
        const callbackStub = new PrivacyResultCallbackStub((result: number) => {
          HiLog.info(TAG, `callback received result=${result}.`);
          finish(result);
        });
        PrivacyCheckProxy.sendRegisterCallbackRequest(remote, callbackStub, finish, onRegistered);
      },
      timeoutMs, Constants.PRIVACY_RESULT_TIMEOUT, 'requestWithCallback');
  }

  /*
   * 查询账号服务地是否支持打开加密文件
   * */
  static checkRegionSupported(context: common.ServiceExtensionContext): Promise<RegionCheckResult> {
    return PrivacyCheckProxy.executeWithConnection<RegionCheckResult>(context,
      (remote: rpc.IRemoteObject, finish: (result: RegionCheckResult) => void) => {
        PrivacyCheckProxy.sendCheckRegionRequest(remote, finish);
      },
      CONNECT_TIMEOUT_MS, REGION_UNSUPPORTED, 'checkRegionSupported');
  }

  private static sendCheckRegionRequest(remote: rpc.IRemoteObject,
    finish: (result: RegionCheckResult) => void): void {
    const data = rpc.MessageSequence.create();
    const reply = rpc.MessageSequence.create();
    const option = new rpc.MessageOption();
    try {
      data.writeInterfaceToken(Constants.DLP_CREDMGR_PRIVACY_CHECK_INTERFACE_TOKEN);
      remote.sendMessageRequest(Constants.COMMAND_CHECK_REGION, data, reply, option)
        .then((result) => {
          if (result.errCode !== 0) {
            HiLog.error(TAG, `checkRegion errCode=${result.errCode}.`);
            finish({ supported: false, area: '' });
            return;
          }
          const interfaceResult = reply.readInt();
          if (interfaceResult !== Constants.INTERFACE_SUCCESS) {
            HiLog.error(TAG, `checkRegion interface error=${interfaceResult}.`);
            finish({ supported: false, area: '' });
            return;
          }
          const regionResult = reply.readInt();
          const area: string = reply.readString();
          HiLog.info(TAG, `checkRegion regionResult=${regionResult}.`);
          finish({ supported: regionResult === 0, area: area });
        })
        .catch((error: Error) => {
          HiLog.wrapError(TAG, error, 'checkRegion exception.');
          finish({ supported: false, area: '' });
        })
        .finally(() => {
          data.reclaim();
          reply.reclaim();
        });
    } catch (error) {
      HiLog.wrapError(TAG, error, 'checkRegion send exception.');
      data.reclaim();
      reply.reclaim();
      finish({ supported: false, area: '' });
    }
  }

  private static sendRegisterCallbackRequest(remote: rpc.IRemoteObject,
    callbackStub: PrivacyResultCallbackStub,
    finish: (result: number) => void,
    onRegistered?: (ok: boolean) => void): void {
    const data = rpc.MessageSequence.create();
    const reply = rpc.MessageSequence.create();
    const option = new rpc.MessageOption();
    const notifyRegistered = (ok: boolean): void => {
      if (onRegistered) {
        onRegistered(ok);
      }
    };
    try {
      data.writeInterfaceToken(Constants.DLP_CREDMGR_PRIVACY_CHECK_INTERFACE_TOKEN);
      data.writeRemoteObject(callbackStub.asObject());
      remote.sendMessageRequest(Constants.COMMAND_REGISTER_PRIVACY_CALLBACK, data, reply, option)
        .then((result) => {
          PrivacyCheckProxy.handleRegisterResponse(result, reply, notifyRegistered, finish);
        })
        .catch((error: Error) => {
          HiLog.wrapError(TAG, error, 'register callback exception.');
          notifyRegistered(false);
          finish(Constants.PRIVACY_RESULT_TIMEOUT);
        })
        .finally(() => {
          data.reclaim();
          reply.reclaim();
        });
    } catch (error) {
      HiLog.wrapError(TAG, error, 'register callback send exception.');
      data.reclaim();
      reply.reclaim();
      notifyRegistered(false);
      finish(Constants.PRIVACY_RESULT_TIMEOUT);
    }
  }

  /*
   * 处理注册回调的响应
   * */
  private static handleRegisterResponse(result: rpc.RequestResult, reply: rpc.MessageSequence,
    notifyRegistered: (ok: boolean) => void, finish: (result: number) => void): void {
    if (result.errCode !== 0) {
      HiLog.error(TAG, `register callback errCode=${result.errCode}.`);
      notifyRegistered(false);
      finish(Constants.PRIVACY_RESULT_TIMEOUT);
      return;
    }
    const interfaceResult = reply.readInt();
    if (interfaceResult !== Constants.INTERFACE_SUCCESS) {
      HiLog.error(TAG, `register callback interface error=${interfaceResult}.`);
      notifyRegistered(false);
      finish(Constants.PRIVACY_RESULT_TIMEOUT);
      return;
    }
    // 注册成功后保持连接， 等待 SEA 回调或者超时
    HiLog.info(TAG, 'callback registered, waiting for SEA notify.');
    notifyRegistered(true);
  }
}