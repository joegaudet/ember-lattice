import EmberRouter from '@embroider/router'
import config from 'test-app/config/environment'

export default class Router extends EmberRouter {
  location = config.locationType
  rootURL = config.rootURL
}

Router.map(function () {
  this.route('grid')
  this.route('editing')
  this.route('ui')
  this.route('bench')
  this.route('sheet')
})
