/*
 * Copyright (c) 2025 Huawei Device Co., Ltd.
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

import { common } from '@kit.AbilityKit';
import { deviceInfo } from '@kit.BasicServicesKit';
import { AlertManager } from './AlertManager';
import { BusinessError } from '@ohos.base';
import { HiLog } from '../../common/base/HiLog';
import Constants from '../../common/constants/constant';
import { OpenDlpFileError } from '../common/OpenDlpFileError/OpenDlpFileError';
import { EMPTY_LOGIN_STRINGS, LoginDialogStrings, PrivacyCheckProxy } from '../../rpc/PrivacyCheck/PrivacyCheckProxy';
import Want from '@ohos.app.ability.Want';

const TAG: string = 'ErrorManager';

abstract class ErrorManager {
  public abstract handle(error: BusinessError): Promise<void>;
}

const LOGIN_RELATED_CODES: Set<number> = new Set<number>([
  Constants.ERR_JS_ACCOUNT_NOT_LOGIN,
  Constants.ERR_JS_APP_NO_ACCOUNT_ERROR,
  Constants.ERR_JS_ACCOUNT_NOT_FOUND,
  Constants.ERR_JS_GET_ACCOUNT_ERROR,
  Constants.ERR_JS_DOMAIN_NO_ACCOUNT,
]);

class PhoneManager extends ErrorManager {
  private async requestPhoneDialog(context: common.ServiceExtensionContext, error: BusinessError) {
    let code = error.code;
    let message = error.message;
    const loginStrings: LoginDialogStrings = LOGIN_RELATED_CODES.has(code)
      ? await PrivacyCheckProxy.getLoginDialogStrings(context)
      : EMPTY_LOGIN_STRINGS;
    let uiExtWant: Want = {
      bundleName: Constants.DLP_MANAGER_BUNDLE_NAME,
      abilityName: 'PhoneDialogUIExtAbility',
      moduleName: 'entry',
      parameters: {
        'ability.want.params.uiExtensionType': 'sys/commonUI',
        'errorCode': code,
        'errorMessage': message,
        'loginTitle': loginStrings.title,
        'loginAction': loginStrings.action,
        'loginContent': loginStrings.content,
      }
    };
    try {
      await context.requestModalUIExtension(uiExtWant);
      HiLog.info(TAG, 'requestPhoneDialog success');
    } catch (err) {
      HiLog.wrapError(TAG, err, 'requestModalUIExtension failed');
    }
  }

  public async handle(error: BusinessError): Promise<void> {
    const context: common.ServiceExtensionContext | undefined = AppStorage.get('viewContext');
    if (!context) {
      HiLog.error(TAG, 'PhoneManager handle viewContext null');
      return;
    }
    const viewContext = context as common.ServiceExtensionContext;
    if (OpenDlpFileError.NOT_NEED_TOAST.has(error.code)) {
      HiLog.info(TAG, `PhoneManager not need toast, code ${error.code}`);
      return;
    }
    if (OpenDlpFileError.NEED_DIALOG.has(error.code)) {
      HiLog.info(TAG, `PhoneManager need dialog, code ${error.code}`);
      await this.requestPhoneDialog(viewContext, error);
      return;
    }
    await AlertManager.viewAbilityPhoneToast(viewContext, error);
  }
}

class PCManager extends ErrorManager {
  public async handle(error: BusinessError): Promise<void> {
    const context: common.ServiceExtensionContext | undefined = AppStorage.get('viewContext');
    if (!context) {
      HiLog.error(TAG, 'PCManager handle viewContext null');
      return;
    }
    const viewContext = context as common.ServiceExtensionContext;
    if (OpenDlpFileError.NOT_NEED_TOAST.has(error.code)) {
      HiLog.info(TAG, `PCManager not need toast, code ${error.code}`);
      return;
    }
    await AlertManager.requestModalUIExtension(viewContext, error);
  }
}

export class ErrorHandlerFactory {
  static createErrorHandle(): ErrorManager {
    if (deviceInfo.deviceType !== Constants.DEVICE_2IN1) {
      HiLog.info(TAG, 'create PhoneHandle');
      return new PhoneManager();
    }
    HiLog.info(TAG, 'create PCHandle');
    return new PCManager();
  }
}