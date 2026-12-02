import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { decode, ValleySave } from '../engine/Valley';

export class ValleyStore {
  private storage: Promise<preferences.Preferences>;
  private writes: Promise<void> = Promise.resolve();

  constructor(context: common.Context) {
    this.storage = preferences.getPreferences(context, { name: 'creek_echo' });
  }

  async load(): Promise<ValleySave> {
    const storage = await this.storage;
    const raw = await storage.get('valley', '');
    return decode(typeof raw === 'string' ? raw : '');
  }

  save(value: ValleySave): Promise<void> {
    const payload = JSON.stringify(value);
    const writing = this.writes.then(async () => {
      const storage = await this.storage;
      await storage.put('valley', payload);
      await storage.flush();
    });
    this.writes = writing.catch(() => {});
    return writing;
  }
}
