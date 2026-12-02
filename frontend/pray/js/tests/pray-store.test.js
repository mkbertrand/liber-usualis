// Copyright 2026 (AGPL-3.0-or-later), Miles K. Bertrand et al.

import test from 'node:test';
import assert from 'node:assert/strict';

import { nextHourTarget, optCookie, optTags, preferredSelect } from '../pray-store.js';

// Hard navigation never consults the clock, so a plain string stands in for the Temporal.PlainDate, and no time is
// given
test('nextHourTarget forbids the next hour in hard navigation', () => {
	let vesperae = {locale: 'en', prayerType: 'officium', date: '2026-10-09', select: 'primarium', occasion: 'vesperae', votives: []};
	assert.deepEqual(nextHourTarget(vesperae, null, null, 'hard'), {
		path: '/en/officium/2026-10-09/completorium',
		occasion: 'completorium',
		allowed: false
	});
});

// Away from the cursus (here a blessing at table), the next hour is in the office the reader prefers, not that of
// the hour they last prayed
test('nextHourTarget offers the preferred office away from the cursus', () => {
	let proPrandio = {locale: 'en', prayerType: 'ritus', date: '2026-10-09', select: 'primarium', occasion: 'pro-prandio', votives: []};
	let lastVesperae = {date: '2026-10-09', prayerType: 'officium', select: 'primarium', occasion: 'vesperae', votives: []};
	assert.equal(nextHourTarget(proPrandio, lastVesperae, null, 'hard', 'officium-parvum-bmv').path, '/en/officium/2026-10-09/officium-parvum-bmv/completorium');
});

// On a cursus hour the next hour follows the office being read
test('nextHourTarget follows the office on the page', () => {
	let vesperae = {locale: 'en', prayerType: 'officium', date: '2026-10-09', select: 'officium-parvum-bmv', occasion: 'vesperae', votives: []};
	assert.equal(nextHourTarget(vesperae, null, null, 'hard', 'primarium').path, '/en/officium/2026-10-09/officium-parvum-bmv/completorium');
});

// A Little Office reader whose last hour prayed was Vespers keeps the Little Office the next day
test('preferredSelect keeps the chosen office, then that of the last hour prayed', () => {
	let lastVesperae = {date: '2026-10-09', select: 'officium-parvum-bmv', occasion: 'vesperae'};
	assert.equal(preferredSelect('primarium', lastVesperae), 'primarium');
	assert.equal(preferredSelect(null, lastVesperae), 'officium-parvum-bmv');
	assert.equal(preferredSelect(null, null), 'primarium');
});

// A cookie without a lifetime is deleted when the browser closes, which reset "In choir" and the choice of office
test('optCookie saves the tags for a year, readable from every page, and deletes the cookie when there are none', () => {
	assert.equal(optCookie(['privata', 'cum-opbmv']), 'opt=privata+cum-opbmv; path=/; max-age=31536000; samesite=lax');
	assert.equal(optCookie(['', 'privata']), 'opt=privata; path=/; max-age=31536000; samesite=lax');
	assert.equal(optCookie([]), 'opt=; path=/; max-age=0; samesite=lax');
});

// refreshSaved() compares these with the tags in memory, to notice a change made in another tab
test('optTags reads the tags out of every cookie', () => {
	assert.deepEqual(optTags('theme=dark; opt=privata+cum-opbmv; other=1'), ['privata', 'cum-opbmv']);
	assert.deepEqual(optTags('opt=privata'), ['privata']);
	assert.deepEqual(optTags('notopt=privata'), []);
	assert.deepEqual(optTags(''), []);
});
