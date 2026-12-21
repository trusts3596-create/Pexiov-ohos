import { Illust, Novel, PixivUser } from './Types';

export function emptyIllust(): Illust {
  return {
    rank: 0,
    id: 0,
    title: '',
    userName: '',
    userId: 0,
    tags: [],
    width: 0,
    height: 0,
    viewCount: 0,
    thumbUrl: '',
    bookmarkCount: 0,
    type: 0,
    pageCount: 1,
    likeCount: 0,
    createDate: '',
    xRestrict: 0,
    aiType: 0,
    comment: '',
    seriesId: 0,
    seriesTitle: '',
    seriesOrder: 0,
    seriesPrevId: 0,
    seriesNextId: 0,
    typeLabel: '插画',
    coverUrl: '',
    masterUrl: '',
    ratingLabel: null,
    pageLabel: null,
    createDateLabel: '',
    isManga: false,
    isUgoira: false,
    pageUrls: [],
    tagTranslations: {},
  };
}

export function emptyNovel(): Novel {
  return {
    id: 0,
    title: '',
    userName: '',
    userId: 0,
    description: '',
    tags: [],
    textCount: 0,
    bookmarkCount: 0,
    coverUrl: '',
    createDate: '',
    isOriginal: false,
    seriesId: 0,
    seriesTitle: '',
    seriesOrder: 0,
    content: '',
    characterCount: 0,
    readingTime: 0,
    viewCount: 0,
    charLabel: '',
    readMinutes: 0,
  };
}

export function emptyUser(): PixivUser {
  return { userId: 0, name: '', avatarUrl: '', profileUrl: '' };
}
