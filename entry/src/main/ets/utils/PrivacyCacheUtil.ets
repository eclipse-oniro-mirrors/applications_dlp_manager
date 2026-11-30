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

import { common } from '@kit.AbilityKit';
import data_preferences from '@ohos.data.preferences';
import Constants from '../common/constants/constant';
import { DeliverUtil } from './DeliverUtil';
import { HiLog } from '../common/base/HiLog';

const TAG = 'PrivacyCacheUtil';

/*
 * dlpmanager 侧隐私声明同意状态本地缓存
 * */

export class PrivacyCacheUtil {
  /*
   * 是否已同意隐私声明（本地缓存视角）
   * */
  static async hasAgreed(context: common.Context): Promise<boolean> {
    if (!DeliverUtil.isOverseaVersion()) {
      return true;
    }
    try {
      const pref = await data_preferences.getPreferences(context, Constants.PRIVACY_PREF_NAME);
      const value = await pref.get(Constants.PRIVACY_PREF_KEY_AGREED, false);
      return value as boolean;
    } catch (error) {
      HiLog.wrapError(TAG, error, 'hasAgreed failed.');
      return false;
    }
  }

  /*
   * 写入本地缓存
   * */
  static async setAgreed(context: common.Context): Promise<void> {
    try {
      const pref = await data_preferences.getPreferences(context, Constants.PRIVACY_PREF_NAME);
      await pref.put(Constants.PRIVACY_PREF_KEY_AGREED, true);
      await pref.flush();
      HiLog.info(TAG, 'setAgreed saved.');
    } catch (error) {
      HiLog.wrapError(TAG, error, 'setAgreed failed.');
    }
  }

  /*
   * 清除本地缓存（账号切换/登出时调用）
   * */
  static async clearAgreed(context: common.Context): Promise<void> {
    try {
      await data_preferences.deletePreferences(context, Constants.PRIVACY_PREF_NAME);
      HiLog.info(TAG, 'clearAgreed done.');
    } catch (error) {
      HiLog.wrapError(TAG, error, 'clearAgreed failed.');
    }
  }
}
