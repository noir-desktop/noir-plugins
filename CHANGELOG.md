# Changelog

## [0.9.1](https://github.com/noir-desktop/noir-plugins/compare/v0.9.0...v0.9.1) (2026-12-27)


### Bug Fixes

* **clipboard:** stop waiting on wl-copy pipes when copying an entry ([6781ed5](https://github.com/noir-desktop/noir-plugins/commit/6781ed52f68c6702bbc51762fb89310451c9e21a))

## [0.9.0](https://github.com/noir-desktop/noir-plugins/compare/v0.8.1...v0.9.0) (2026-12-24)


### Features

* **umbriel-scratchpad:** show one bar icon per scratchpad ([1ca6647](https://github.com/noir-desktop/noir-plugins/commit/1ca664712837f45c26ae1e4f98f8b75def52ba7b))

## [0.8.1](https://github.com/noir-desktop/noir-plugins/compare/v0.8.0...v0.8.1) (2026-12-22)


### Bug Fixes

* **tasks,notes:** add refresh button and save task edit on outside click ([3339fc3](https://github.com/noir-desktop/noir-plugins/commit/3339fc367096cb0d2d5a248ecb5b7db3938fa636))
* **tasks,notes:** reopen done tasks and contrast selected chip dot ([723506a](https://github.com/noir-desktop/noir-plugins/commit/723506addb7a6a07ef306509e55843552c2fd371))

## [0.8.0](https://github.com/noir-desktop/noir-plugins/compare/v0.7.2...v0.8.0) (2026-12-22)


### Features

* **launcher:** answer /task and /note queries from tasks and notes ([e9bb6ad](https://github.com/noir-desktop/noir-plugins/commit/e9bb6ad30165c5fa4c64a29e3a484aeaff0c1dbf))
* **notes:** add notes plugin with store, card, editor and bar panel ([b3c5f12](https://github.com/noir-desktop/noir-plugins/commit/b3c5f12de0d10304908249fd21ff4b41a27c3a41))
* **tasks:** add tasks plugin with store, card and bar panel ([1f4561d](https://github.com/noir-desktop/noir-plugins/commit/1f4561df9edc8dc1f547358056865357c6dadf19))


### Bug Fixes

* **notes:** align widget layout, notebook tabs and bar panel ([f581892](https://github.com/noir-desktop/noir-plugins/commit/f581892e31ccc9f92d65bd1f32009671d9c9f642))
* **plugins:** let tasks and notes panels own their header ([00609cb](https://github.com/noir-desktop/noir-plugins/commit/00609cbeb1fd99f479d63b3b4191c9ac67a07ec8))
* **tasks:** align widget layout, add inline edit and footer input ([5b5ba13](https://github.com/noir-desktop/noir-plugins/commit/5b5ba13085fe5db4b46eb6d25d32292989390500))

## [0.7.2](https://github.com/noir-desktop/noir-plugins/compare/v0.7.1...v0.7.2) (2026-12-22)


### Bug Fixes

* **pomodoro:** scale countdown face with widget size ([0aae577](https://github.com/noir-desktop/noir-plugins/commit/0aae5770a8d72d6c7465bbef545738750ad21ea8))

## [0.7.1](https://github.com/noir-desktop/noir-plugins/compare/v0.7.0...v0.7.1) (2026-12-21)


### Bug Fixes

* **ai-usage:** account for ColumnLayout row gaps in widgetHeight ([b83d396](https://github.com/noir-desktop/noir-plugins/commit/b83d396147c556032eee46c0af5818a085f573bd))

## [0.7.0](https://github.com/noir-desktop/noir-plugins/compare/v0.6.0...v0.7.0) (2026-12-21)


### Features

* **ai-usage:** add desktop widget card with provider tabs ([824cb4b](https://github.com/noir-desktop/noir-plugins/commit/824cb4b5ee9e5d223f280b9b7debbbdd79092491))
* **plugins:** cava spectrum as a desktop widget card ([0f67707](https://github.com/noir-desktop/noir-plugins/commit/0f67707b64aad0020239a658f3eddffc7494ea98))
* **pomodoro:** add icons, uniform widget padding and noir-ui timer input ([76a80c1](https://github.com/noir-desktop/noir-plugins/commit/76a80c1084eff9a693c4fd1511d0559d635b9ce5))
* **pomodoro:** lock active modes and share timer controls ([069f01d](https://github.com/noir-desktop/noir-plugins/commit/069f01d175d4db7615e7661d8bb98e92b3628432))
* **pomodoro:** redesign native timer and desktop clock ([99871fc](https://github.com/noir-desktop/noir-plugins/commit/99871fc1b00ab0a64625a824a45cc0b05ce724d5))


### Bug Fixes

* **cava-visualizer:** fix bar alignment, height and idle layout ([5707ac8](https://github.com/noir-desktop/noir-plugins/commit/5707ac8d8f579377f46ec9659fd17c39c13cfce0))
* **pomodoro:** opt widget card into clicks ([d518813](https://github.com/noir-desktop/noir-plugins/commit/d518813076ca1588d84dc004dddfd06fac7aedea))

## [0.6.0](https://github.com/noir-desktop/noir-plugins/compare/v0.5.0...v0.6.0) (2026-12-21)


### Features

* **plugins:** add clipboard notes and translation providers ([71d76a7](https://github.com/noir-desktop/noir-plugins/commit/71d76a7245da24fe38d10a9b1dbec18cbbc7711f))

## [0.5.0](https://github.com/noir-desktop/noir-plugins/compare/v0.4.0...v0.5.0) (2026-12-19)


### Features

* **umbriel-scratchpad:** close panel and focus window on open ([c1e2112](https://github.com/noir-desktop/noir-plugins/commit/c1e21126155418cefd77d62f1d32f708afb63f7b))


### Bug Fixes

* **umbriel-scratchpad:** resolve desktop entry fallback and file:// icon paths ([9393131](https://github.com/noir-desktop/noir-plugins/commit/939313123dec55094ce784678648473557325a70))

## [0.4.0](https://github.com/noir-desktop/noir-plugins/compare/v0.3.2...v0.4.0) (2026-12-19)


### Features

* **ai-usage:** adopt host plugin settings ([94a7ac0](https://github.com/noir-desktop/noir-plugins/commit/94a7ac0d3b94b2c0cc23645ff99e11c63d76a111))
* **pomodoro:** add configurable plugin settings ([e17499a](https://github.com/noir-desktop/noir-plugins/commit/e17499ace4c4faf6267aaa9819b3b6c379608696))
* **umbriel-scratchpad:** add native stream plugin ([2a498cc](https://github.com/noir-desktop/noir-plugins/commit/2a498cc1119a7745578ce27a139765d4b5b0adbe))
* **umbriel-scratchpad:** add panel and install layout ([bfd6389](https://github.com/noir-desktop/noir-plugins/commit/bfd63899d36a0f65f4174a21a101b0d67fcd63a2))
* **umbriel-scratchpad:** add pure scratchpad logic ([c6f1120](https://github.com/noir-desktop/noir-plugins/commit/c6f1120723e3adc05f705152418eb6aef25ed5aa))


### Bug Fixes

* **umbriel-scratchpad:** add native Obsidian and Spotify icons ([4620cbd](https://github.com/noir-desktop/noir-plugins/commit/4620cbdf8d73fda841c3fd9e5b8a8a7a98467842))
* **umbriel-scratchpad:** keep panel rows in stable order ([db4f04e](https://github.com/noir-desktop/noir-plugins/commit/db4f04e47f88472168ee7dd7954a1a1ddcbf9fe3))
* **umbriel-scratchpad:** resolve native app icons ([af3ce79](https://github.com/noir-desktop/noir-plugins/commit/af3ce798086ddbacca791aefb9202cb0643f017c))
* **umbriel-scratchpad:** resolve PWA application icons ([79700d1](https://github.com/noir-desktop/noir-plugins/commit/79700d1f3245a129bf74a7bd630a265c40238ace))
* **umbriel-scratchpad:** start its windows stream ([200c169](https://github.com/noir-desktop/noir-plugins/commit/200c169a7cf5611873356262738d76cf223a1729))

## [0.3.2](https://github.com/noir-desktop/noir-plugins/compare/v0.3.1...v0.3.2) (2026-12-19)


### Bug Fixes

* **ai-usage:** nest noir-ui submodule inside the plugin ([315b236](https://github.com/noir-desktop/noir-plugins/commit/315b236eea1e86900f57ac54d1c1c6e4160ee80b))

## [0.3.1](https://github.com/noir-desktop/noir-plugins/compare/v0.3.0...v0.3.1) (2026-12-18)


### Bug Fixes

* **ai-usage:** restore shared Noir UI icons ([1c8bf9d](https://github.com/noir-desktop/noir-plugins/commit/1c8bf9d37089e1e573716725e938297f55e06f05)), closes [#4](https://github.com/noir-desktop/noir-plugins/issues/4)

## [0.3.0](https://github.com/noir-desktop/noir-plugins/compare/v0.2.0...v0.3.0) (2026-12-18)


### Features

* **ai-usage:** add standalone native usage plugin ([8aa73a4](https://github.com/noir-desktop/noir-plugins/commit/8aa73a43f0190399be90c022b666a2ad42767923))
* **pomodoro:** provide countdown progress data ([c05d5eb](https://github.com/noir-desktop/noir-plugins/commit/c05d5eba088d61f821c65c7baa9f0bcba0fa01b6))
