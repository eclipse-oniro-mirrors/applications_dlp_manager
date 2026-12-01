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

import { common, Want } from '@kit.AbilityKit';
import Constants from '../common/constants/constant';
import { PrivacyCheckProxy } from '../rpc/PrivacyCheck/PrivacyCheckProxy';
import { PrivacyCacheUtil } from './PrivacyCacheUtil';
import { DeliverUtil } from './DeliverUtil';
import { HiLog } from '../common/base/HiLog';


const TAG = 'PrivacyCheckHelper';

const PRIVACY_UI_TIMEOUT_MS: number = 180 * 1000;

/*
 * 隐私声明检查
 * */
export class PrivacyCheckHelper {
  static async ensureAgreed(context: common.ServiceExtensionContext,
    src: string = 'unknown', scene: string = 'encrypt'): Promise<boolean> {
    if (!DeliverUtil.isOverseaVersion()) {
      return true;
    }
    // 本地缓存
    try {
      const cached = await PrivacyCacheUtil.hasAgreed(context);
      if (cached) {
        HiLog.info(TAG, 'local cache: agreed.');
        return true;
      }
    } catch (error) {
      HiLog.wrapError(TAG, error, 'local cache check failed, fallback to remote.');
    }

    // IPC 通过 dlpcredmgr 查询状态
    const result = await PrivacyCheckProxy.check(context);
    HiLog.info(TAG, `remote check result=${result}.`);
    if (result === Constants.PRIVACY_RESULT_AGREED) {
      try {
        await PrivacyCacheUtil.setAgreed(context);
      } catch (error) {
        HiLog.wrapError(TAG, error, 'setAgreed failed, ignore.');
      }
      return true;
    }

    // dlpcremgr没有记录，则拉起隐私通知
    const uiResult = await PrivacyCheckHelper.showPrivacyUI(context, src, scene);
    HiLog.info(TAG, `ui result=${uiResult}.`);
    if (uiResult === Constants.PRIVACY_RESULT_AGREED) {
      try {
        await PrivacyCacheUtil.setAgreed(context);
      } catch (error) {
        HiLog.wrapError(TAG, error, 'setAgreed failed, ignore.');
      }
      return true;
    }
    return false;

  }

  // 拉起隐私声明
  private static async showPrivacyUI(context: common.ServiceExtensionContext,
    src: string = 'unknown', scene: string = 'encrypt'): Promise<number> {
    const want: Want = {
      bundleName: Constants.DLP_CREDMGR_BUNDLE_NAME,
      moduleName: 'entry',
      abilityName: Constants.DLP_CREDMGR_PRIVACY_CHECK_ABILITY_NAME_UI,
      parameters: {
        'ability.want.params.uiExtensionType': 'sys/commonUI',
        'src': src,
        'bizScene': scene
      }
    };

    // 先 connect SEA 注册 callback，等待注册确认后再拉起 UI
    let registeredResolve: (ok: boolean) => void = () => {};
    const registeredPromise: Promise<boolean> = new Promise<boolean>((resolve: (ok: boolean) => void) => {
      registeredResolve = resolve;
    });
    const resultPromise = PrivacyCheckProxy.requestWithCallback(context, PRIVACY_UI_TIMEOUT_MS,
      (ok: boolean) => registeredResolve(ok));
    const registered: boolean = await registeredPromise;
    if (!registered) {
      HiLog.error(TAG, 'callback register failed, skip requestModalUIExtension.');
      return await resultPromise;
    }

    // 拉起 UEA
    try {
      HiLog.info(TAG, 'requestModalUIExtension start.');
      await context.requestModalUIExtension(want);
      HiLog.info(TAG, 'requestModalUIExtension resolved, waiting for SEA callback.');
    } catch (error) {
      HiLog.wrapError(TAG, error, 'requestModalUIExtension failed.');
      return Constants.PRIVACY_RESULT_TIMEOUT;
    }

    // 等待SEA 回调
    const finalResult = await resultPromise;
    HiLog.info(TAG, `callback final result=${finalResult}.`);
    return finalResult;
  }
}