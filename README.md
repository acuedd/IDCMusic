# IDCMusic
a music app acapella songs of IDC

## [3.4.1] - Nov 8th, 2021
* Adding improvement of user interface.
* Adding option to share a name of song.
* Improvement of cache manager of images when connection is limited. 
* Adding authentication of users. 
* Improve of general performance. 

## [3.2.0] - May 17th, 2021
* Fixing player widget to update data when play another song of playlist 
* Fixing selection of playlist to play right song 
* Change ui image to player widget, to improve performance it quit a record animation, in devices with small memory runs with delay, it's better quit and put a static image
* Adding first attemp of widget player 
* Adding widget player to Bottom Navigation Bar, above of tab navigator

## [3.1.2] - April 30th, 2021
* Fixing info about appstore
* Adding next version in pubspect
* Fixing version to iOS

## [3.0.1] - April 3rd, 2021
* Adding support to change and load playliste witn user interaction
* Adding suport to Audioplayers library 
* Create a search bar and models 
* Addding support to change theme of app and makes more customizable 
* Adding about page and include support to 'contact me' and 'email me'

## [3.0.0] - December 3rd, 2020
* Remove BLoC pattern because it's not functionality to behavior of app
* Refactor all the app to Providers patthern 
* Adding abstract classes to manage states in models 
* Creating a home model and consume API 
* Creating animations to app 
* Creating albums carrousel to see in home screen

## [2.7.0] - Sept 25th, 2020
* Webpage ready to load a musical library
* Creating a API in backend to consume songs 
* Create models to include metadata of songs 
* Adding filters in API of resources 
* Adding API to see information about authors 

## [2.5.0] - May 25th, 2020
* Improve behavior when load another playlist 
* Fixing a performance, the app takes a lot of memory in devices with middle gamma
* Create a backend to save all songs, albums and authors 


## [2.4.0] - April 3rd, 2020
* Adding support to Bloc patther to manage all project
* Create a user iterface to navite between albums and songs

## [2.0.8] - March 1st, 2020
* Creating a storyboard to Acapella Music

## [2.0.7] - October 12th, 2019
* Fixing a select date of baptism and birthday

## [2.0.5] - October 11th, 2019
* Adding presentation dialog
* Adding option in about for display sponsor
* Adding contact me to whatsapp

## [2.0.4] - October 9th, 2019
* Fix in colors of charts in admissions statistics
* Adding detail list of admissions


## [2.0.2] - September 30th, 2019
* Various fixes to performance

## [2.0.1] - September 30th, 2019
* Adding support to statisctics admissions for events
* Adding Checkout to income in admissions

## [1.0.3] - September 30th, 2019
* Adding support to admissions for events

## [1.0.0] - September 23th, 2019
* Adding support for Schedule
* Adding support for assign speakers to Events
* Adding screen for speakers

## [0.6.0] - September 15th, 2019
* Deploy fist version of events

## [0.4.0] - September 3rd, 2019

* First beta release

## [0.1.0] - August 24th, 2019

* First alpha release


<!-- nybo:managed:start:stack-summary -->
## Stack

Flutter + SharedPreferences + archivos JSON en documentos de la app + ninguna auth
<!-- nybo:managed:end:stack-summary -->

<!-- nybo:managed:start:quick-start -->
## Quick Start

```sh
cd idcmusic
fvm flutter pub get
fvm flutter run            # dispositivo o emulador Android
fvm flutter test           # tests
fvm flutter analyze --no-pub
```
<!-- nybo:managed:end:quick-start -->
