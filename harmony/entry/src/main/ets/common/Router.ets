import { Illust, Novel } from './Types';

/** Simple in-app route record (pages read their params from here). */
export class Route {
  name: string;
  illust: Illust | undefined;
  novel: Novel | undefined;
  userId: number;
  text: string;
  heroId: string;

  constructor(name: string, illust?: Illust, novel?: Novel, userId?: number, text?: string, heroId?: string) {
    this.name = name;
    this.illust = illust;
    this.novel = novel;
    this.userId = userId === undefined ? 0 : userId;
    this.text = text === undefined ? '' : text;
    this.heroId = heroId === undefined ? '' : heroId;
  }
}

export const ROUTE_DETAIL: string = 'detail';
export const ROUTE_VIEWER: string = 'viewer';
export const ROUTE_ACTOR: string = 'actor';
export const ROUTE_NOVEL_READER: string = 'novel_reader';
export const ROUTE_SETTINGS: string = 'settings';
export const ROUTE_LOGIN: string = 'login';
export const ROUTE_DOWNLOADS: string = 'downloads';
export const ROUTE_HIDDEN: string = 'hidden';
export const ROUTE_FAVORITES: string = 'favorites';
export const ROUTE_HISTORY: string = 'history';
