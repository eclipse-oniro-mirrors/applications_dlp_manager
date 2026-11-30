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

import ServiceExtensionAbility from '@ohos.app.ability.ServiceExtensionAbility';
import Want from '@ohos.app.ability.Want';
import common from '@ohos.app.ability.common';
import rpc from '@ohos.rpc';
import { HiLog } from '../common/base/HiLog';
import { PrivacyCheckHelper } from '../utils/PrivacyCheckHelper';
import Constants from '../common/constants/constant';
import commonEventManager from '@ohos.commonEventManager';

const TAG = 'PrivacyGateAbility';

/*
 * 隐私声明门 SEA (ServiceExtensionAbility)。
 */

export default class PrivacyGateServiceAbility extends ServiceExtensionAbility {
  async onRequest(want: Want, startId: number): Promise<void> {
    HiLog.info(TAG, `onRequest startId=${startId}`);
    const sessionId: string = (want?.parameters?.['privacySessionId'] as string) ?? '';
    const scene: string = (want?.parameters?.['scene'] as string) ?? '';
    const src: string = (want?.parameters?.['src'] as string) ?? 'unknown';
    const bizScene: string = (want?.parameters?.['bizScene'] as string) ?? 'encrypt';
    HiLog.info(TAG, `onRequest scene=${scene} bizScene=${bizScene}`);

    // 地区不支持
    if (scene === 'regionUnsupported') {
      const area: string = (want?.parameters?.['area'] as string) ?? '';
      await PrivacyGateServiceAbility.showRegionUnsupportedUI(this.context, sessionId, src, bizScene, area);
      return;
    }

    let result: number = Constants.PRIVACY_RESULT_TIMEOUT;

    try {
      const agreed = await PrivacyCheckHelper.ensureAgreed(this.context, src, bizScene);
      result = agreed ? Constants.PRIVACY_RESULT_AGREED : Constants.PRIVACY_RESULT_REJECTED;
      HiLog.info(TAG, `ensureAgreed result=${result}.`);
    } catch (error) {
      HiLog.wrapError(TAG, error, 'ensureAgreed failed.');
      result = Constants.PRIVACY_RESULT_TIMEOUT;
    }

    const publishData: commonEventManager.CommonEventPublishData = {
      parameters: {
        'privacySessionId': sessionId,
        'result': result
      }
    };
    commonEventManager.publish('privacy_gate_result', publishData, (err) => {
      if (err) {
        HiLog.wrapError(TAG, err, 'commonEvent publish failed.');
      } else {
        HiLog.info(TAG, 'commonEvent published.');
      }
    });
  }

  /*
   * 显示地区不支持错误页
   */
  private static async showRegionUnsupportedUI(
    context: common.ServiceExtensionContext, sessionId: string,
    src: string = 'unknown', bizScene: string = 'encrypt', area: string = ''): Promise<void> {
    const want: Want = {
      bundleName: Constants.DLP_CREDMGR_BUNDLE_NAME,
      moduleName: 'entry',
      abilityName: Constants.DLP_CREDMGR_PRIVACY_CHECK_ABILITY_NAME_UI,
      parameters: {
        'ability.want.params.uiExtensionType': 'sys/commonUI',
        'scene': 'regionUnsupported',
        'bizScene': bizScene,
        'privacySessionId': sessionId,
        'src': src,
        'area': area
      }
    };
    try {
      HiLog.info(TAG, 'showRegionUnsupportedUI requestModalUIExtension start.');
      await context.requestModalUIExtension(want);
      HiLog.info(TAG, 'showRegionUnsupportedUI resolved.');
    } catch (error) {
      HiLog.wrapError(TAG, error, 'showRegionUnsupportedUI requestModalUIExtension failed.');
    }
  }

  onCreate(want: Want): void {
    HiLog.info(TAG, 'onCreate');
  }

  onConnect(want: Want): rpc.RemoteObject {
    HiLog.info(TAG, 'onConnect');
    const stub: rpc.RemoteObject = new rpc.RemoteObject('PrivacyGateStub');
    return stub;
  }

  onDisconnect(want: Want): void {
    HiLog.info(TAG, 'onDisconnect');
  }

  onDestroy(): void {
    HiLog.info(TAG, 'onDestroy');
  }
}
