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

import { systemParameterEnhance } from '@kit.BasicServicesKit';
import { HiLog } from '../common/base/HiLog';

const TAG = 'DeliverUtil';

/*
 * 海外版本判断工具类
 * */
export class DeliverUtil {
  private static isOversea: boolean | undefined = undefined;

  public static isOverseaVersion(): boolean {
    if (DeliverUtil.isOversea === undefined) {
      try {
        DeliverUtil.isOversea = systemParameterEnhance.getSync('const.cust.is_oversea', 'false') === 'true';
      } catch (error) {
        HiLog.wrapError(TAG, error, 'getSync const.cust.is_oversea failed, fallback false.');
        DeliverUtil.isOversea = false;
      }
    }
    return DeliverUtil.isOversea;
  }
}
