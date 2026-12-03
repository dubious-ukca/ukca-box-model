module get_inputs_shell_mod

  !! Module holding the get inputs driver: which reads the box configuration
  !! and works out the required inputs for the box model

  use umprintmgr, only: umMessage, umPrint
  use ereport_mod, only: ereport

  implicit none

  private

  public :: get_inputs_shell

  !> Module name for logging and error reporting
  character(len=*), parameter :: mod_name = "get_inputs_shell_mod"

contains

  subroutine get_inputs_shell(namelist_path, output_file)

    !! Run the get inputs driver: read the box config namelist and make the
    !! required inputs file.

    use box_config_mod, only: read_box_config, box_config_type
    use box_jules_mod, only: setup_jules

    use box_internal_ukca_config_mod, only: setup_internal_ukca_config, &
                                            read_internal_ukca_config

    use box_environment_mod, only: get_envgroup_varnames

    use box_tracer_mod, only: get_tracer_varnames

    use box_ntp_mod, only: get_ntp_varnames

    use box_photol_mod, only: box_photol_setup, get_photol_reaction_data

    use box_config_validator_mod, only: validate_config

    use get_inputs_io_mod, only: write_required_inputs

    !> Path to the box config namelist, which names the other input files
    character(len=*), intent(in) :: namelist_path
    !> Path to the output file for the required inputs
    character(len=*), intent(in) :: output_file

    !> The box model configuration, read from the box config namelist
    type(box_config_type) :: cfg

    call umPrint("Starting Get Inputs shell", src=mod_name)

    ! don't need to check input files to get the required inputs for the model
    call read_box_config(namelist_path, cfg, check_input_files=.false.)

    call umPrint("Successfully read box config namelist", src=mod_name)

    ! perform checks on input configuration
    call validate_config(cfg)

    ! call jules setup to initialise land surface type indices
    call setup_jules(cfg%ntype)

    ! setup photolysis
    call box_photol_setup(cfg)

    ! set up UKCA's internal configuration from the box config
    call setup_internal_ukca_config(cfg)

    ! set options from ukca internal configuration
    call read_internal_ukca_config()

    ! get photolysis
    call get_photol_reaction_data()

    ! generate the tracer variable list based upon the model configuration
    call get_tracer_varnames()

    ! generate the non-transported prognostic variable list based upon the
    ! model configuration
    call get_ntp_varnames()

    ! generate the environment variable list based upon the model configuration
    call get_envgroup_varnames()

    ! write the required inputs to a file
    call umPrint("Writing required inputs to file: " // trim(output_file), &
                 src=mod_name)
    call write_required_inputs(output_file, namelist_path)

    ! create an output file that contains information on all the required
    ! inputs - tracers, env fields and non-transported prognostic variables
    call umPrint("Ending Get Inputs shell", src=mod_name)

  endsubroutine get_inputs_shell

endmodule get_inputs_shell_mod

