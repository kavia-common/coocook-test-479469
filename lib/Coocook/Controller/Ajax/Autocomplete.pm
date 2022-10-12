package Coocook::Controller::Ajax::Autocomplete;

use Coocook::Base qw(Moose);

use DateTime;

BEGIN { extends 'Coocook::Controller' }

sub base : Chained('/base') PathPart('autocomplete') CaptureArgs(0) { }

# TODO limit number of results
# TODO sanitize input?
# TODO split words in input

sub organizations_users : GET HEAD Chained('base') Args(0)
  RequiresCapability('autocomplete_organizations')    # wrap these two lines
  RequiresCapability('autocomplete_users') {
    my ( $self, $c ) = @_;

    my $organizations_users = $c->model('Autocomplete')
      ->organizations_users( $c->req->params->get('search'), [ $c->req->params->get_all('ignore') ] );

    $organizations_users
      or $c->detach('/error/bad_request');

    $c->stash( ajax_response => $organizations_users );
}

sub users : GET HEAD Chained('base') Args(0) RequiresCapability('autocomplete_users') {
    my ( $self, $c ) = @_;

    my $users = $c->model('Autocomplete')
      ->users( $c->req->params->get('search'), [ $c->req->params->get_all('ignore') ] );

    $users
      or $c->detach('/error/bad_request');

    $c->stash( ajax_response => $users );
}

__PACKAGE__->meta->make_immutable;

1;
