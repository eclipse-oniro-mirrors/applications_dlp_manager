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

import rpc from '@ohos.rpc';
import Constants from '../../common/constants/constant';
import { HiLog } from '../../common/base/HiLog';

const TAG = 'PrivacyResultCallbackStub';

/*
 * dlp_manager 侧隐私声明结果回调stub
 * */
export class PrivacyResultCallbackStub extends rpc.RemoteObject {
  private finished: boolean = false;
  private readonly finish: (result: number) => void;

  constructor(finish: (result: number) => void) {
    super('PrivacyResultCallbackStub');
    this.finish = finish;
  }

  asObject(): rpc.IRemoteObject {
    return this;
  }

  async onRemoteMessageRequest(code: number, data: rpc.MessageSequence): Promise<boolean> {
    if (!data) {
      HiLog.error(TAG, 'onRemoteMessageRequest: data invalid.');
      return false;
    }
    HiLog.info(TAG, `onRemoteMessageRequest code=${code}.`);
    if (this.finished) {
      HiLog.info(TAG, 'already finished, skip.');
      return true;
    }
    try {
      const token = data.readInterfaceToken();
      if (token !== Constants.DLP_CREDMGR_PRIVACY_CHECK_INTERFACE_TOKEN) {
        return false;
      }
    } catch (error) {
      HiLog.wrapError(TAG, error, 'readInterfaceToken failed.');
      return false;
    }
    if (code === Constants.COMMAND_ON_PRIVACY_AGREED) {
      this.finished = true;
      HiLog.info(TAG, 'onAgreed callback.');
      this.finish(Constants.PRIVACY_RESULT_AGREED);
      return true;
    }
    if (code === Constants.COMMAND_ON_PRIVACY_REJECTED) {
      this.finished = true;
      HiLog.info(TAG, 'onRejected callback.');
      this.finish(Constants.PRIVACY_RESULT_REJECTED);
      return true;
    }
    HiLog.error(TAG, `unsupported code: ${code}.`);
    return false;
  }
}