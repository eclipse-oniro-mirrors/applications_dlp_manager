/*
 * Copyright (c) 2025-2026 Huawei Device Co., Ltd.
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

import UIExtensionContentSession from '@ohos.app.ability.UIExtensionContentSession';
import { AlertManager } from '../OpenDlpFile/manager/AlertManager';
import Want from '@ohos.app.ability.Want';
import { BusinessError } from '@ohos.base';
import { HiLog } from '../common/base/HiLog';
import { AlertDialog } from '@kit.ArkUI';
import Constants from '../common/constants/constant';
import { common } from '@kit.AbilityKit';
import { DLPMaterialUtil } from '../utils/DLPMaterialUtil';
import { MaterialType } from '../common/enum/MaterialEnum';

const TAG = 'PhoneDialog';

@Entry()
@Component
struct Index {
  private want = AppStorage.get('PhoneDialogUIExtWant') as Want | undefined;
  private session = AppStorage.get('PhoneDialogUIExtSession') as UIExtensionContentSession | undefined;
  private errorDialog: CustomDialogController | null = null;
  private context: common.UIExtensionContext = this.getUIContext().getHostContext() as common.UIExtensionContext;
  private loginDialogTitle: ResourceStr = '';
  private loginButtonContent: ResourceStr = '';
  private loginContent: ResourceStr = '';
  private loginDialog: CustomDialogController = new CustomDialogController({
    builder: AlertDialog({
      primaryTitle: this.loginDialogTitle,
      content: this.loginContent,
      primaryButton: {
        value: $r('app.string.ban'),
        action: async () => {
          this.cancelAction();
        },
      },
      secondaryButton: {
        value: this.loginButtonContent,
        action: async () => {
          const ctx = this.getUIContext()?.getHostContext() as common.UIAbilityContext;
          if (!ctx) {
            return;
          }
          try {
            ctx.startAbility({
              bundleName: 'com.huawei.hmos.settings',
              abilityName: 'com.huawei.hmos.settings.MainAbility',
              uri: 'hms_account_home_settings'
            })
          } catch (error) {
            HiLog.wrapError(TAG, error, 'startAbility failed.');
          }
          this.cancelAction();
        }
      },
    }),
    cancel: () => {
      this.cancelAction();
    },
    systemMaterial: DLPMaterialUtil.getMaterial(MaterialType.DIALOG),
    edgeLightMode: DLPMaterialUtil.getEdgeLightMode(),
    distortionMode: DLPMaterialUtil.getDistortionMode()
  })

  getExternalResourceString(bundle: string, module: string, resourceName: string): string {
    try {
      let ctx = this.context.createModuleContext(bundle, module);
      HiLog.info(TAG, 'getExternalResourceString get context from: ' + ctx.applicationInfo.name);
      let str = ctx.resourceManager.getStringByNameSync(resourceName);
      return str;
    } catch (e) {
      let error = e as BusinessError;
      HiLog.error(TAG, 'getExternalResourceString error: ' + error.code + ' ' + error.message);
      return '';
    }
  }

  private cancelAction(): void {
    HiLog.info(TAG, 'cancelAction');
    if (!this.session) {
      return;
    }
    try {
      this.session.terminateSelfWithResult({ resultCode: 0 });
    } catch (error) {
      HiLog.wrapError(TAG, error, 'PhoneDialog terminateSelfWithResult failed');
    }
  }

  private getDialogConfig(message: Resource | string): void {
    if (!this.errorDialog) {
      this.errorDialog = new CustomDialogController({
        builder: AlertDialog({
          content: message,
          primaryButton: {
            value: $r('app.string.da_button'),
            action: () => {
              this.cancelAction();
            }
          }
        }),
        cancel: () => {
          this.cancelAction();
        },
        systemMaterial: DLPMaterialUtil.getMaterial(MaterialType.DIALOG),
        edgeLightMode: DLPMaterialUtil.getEdgeLightMode(),
        distortionMode: DLPMaterialUtil.getDistortionMode()
      });
    }
  }

  private showErrorDialog(): void {
    try {
      let errorMsg = {} as BusinessError;
      const errorCode = this.want?.parameters?.errorCode ?? Constants.DEFAULT_ERROR_CODE;
      const errorMessage = this.want?.parameters?.errorMessage ?? '';
      errorMsg.code = errorCode as number;
      errorMsg.message = errorMessage as string;
      if (errorMsg.code === Constants.ERR_JS_ACCOUNT_NOT_LOGIN) {
        this.loginDialog.open();
        return;
      }
      const errInfo: Record<string, Resource> = AlertManager.getAlertMessage(errorMsg);
      const msg = errInfo.msg ?? '';
      this.getDialogConfig(msg);
      this.errorDialog?.open();
    } catch (err) {
      HiLog.wrapError(TAG, err, 'showErrorDialog failed');
      this.cancelAction();
    }
  }

  aboutToAppear() {
    HiLog.info(TAG, 'PhoneDialog aboutToAppear');
    let titleParam = this.want?.parameters?.loginTitle as string | undefined;
    let actionParam = this.want?.parameters?.loginAction as string | undefined;
    let contentParam = this.want?.parameters?.loginContent as string | undefined;
    let str = titleParam && titleParam.length > 0 ? titleParam :
      this.getExternalResourceString(Constants.DLP_CREDMGR_BUNDLE_NAME, 'entry', 'encrypt_page_login_title');
    this.loginDialogTitle = str.length > 0 ? str : '';
    str = actionParam && actionParam.length > 0 ? actionParam :
      this.getExternalResourceString(Constants.DLP_CREDMGR_BUNDLE_NAME, 'entry', 'encrypt_page_login_action');
    this.loginButtonContent = str.length > 0 ? str : '';
    str = contentParam && contentParam.length > 0 ? contentParam :
      this.getExternalResourceString(Constants.DLP_CREDMGR_BUNDLE_NAME, 'entry', 'view_file_verify_account');
    this.loginContent = str.length > 0 ? str : '';
    this.showErrorDialog();
  }

  aboutToDisappear() {
    HiLog.info(TAG, 'PhoneDialog aboutToDisappear');
    this.errorDialog?.close();
    this.errorDialog = null;
  }

  build() {
  }
}