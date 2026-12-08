module box_config_validator_mod

  !! Module for validating the configuration of the UKCA box model.

  ! TODO - big task to expand this to cover all configuration options

  use ukca_api_mod, only: ukca_maxlen_message
  use ereport_mod, only: ereport
  use box_err_codes_mod, only: box_errcode_config_range

  implicit none

  private

  public :: validate_config
  public :: validate_environment_inputs
  public :: validate_environment

  !> Module name for error reporting
  character(len=*), parameter :: mod_name = "box_config_validator_mod"

contains

  subroutine validate_config(cfg)

    !! Validate the inputted configuration

    use box_config_mod, only: box_config_type

    !> The configuration to validate
    type(box_config_type), intent(in) :: cfg

    ! Validate i_mode_nucscav
    call check_int_in_range(cfg%i_mode_nucscav, "i_mode_nucscav", 1, 3)

  endsubroutine validate_config

  subroutine validate_environment_inputs(cfg, env)

    !! Check the environment read from the namelist, before any fields are
    !! derived from it, against what the box config needs. Each problem is
    !! reported as a warning that says why the field is needed and how to fix
    !! it, then the run stops once if there were any. Anything not covered
    !! here is caught later by validate_environment.

    use ukca_api_mod, only: ukca_get_config
    use photol_api_mod, only: photol_fastjx
    use box_config_mod, only: box_config_type
    use box_environment_mod, only: box_environment_type, is_missing
    use box_err_codes_mod, only: box_errcode_env_missing

    !> The box configuration
    type(box_config_type), intent(in) :: cfg
    !> The box environment, as read from the environment namelist
    type(box_environment_type), intent(in) :: env
    !> True if UKCA needs co2
    logical :: l_need_co2
    !> True if UKCA needs n2
    logical :: l_need_n2
    !> True if UKCA needs o2
    logical :: l_need_o2
    !> True if UKCA needs ch4
    logical :: l_need_ch4
    !> True if UKCA needs h2
    logical :: l_need_h2
    !> Comma separated names of the fields with problems
    character(len=ukca_maxlen_message) :: problem_names
    !> Number of fields with problems
    integer :: n_problems
    !> Error code for error reporting
    integer :: err_code
    !> Error message for error reporting
    character(len=ukca_maxlen_message) :: err_message
    !> Name of the routine for error reporting
    character(len=*), parameter :: routine_name = &
                                   mod_name//":validate_environment_inputs"

    problem_names = ""
    n_problems = 0

    ! fields needed by derive_env_variables
    if(is_missing(env%theta(1, 1, 1))) then
      call report_problem("theta", "theta must be set in core_environment;"// &
                          " t_theta_levels is derived from it.")
    endif
    if(is_missing(env%pstar(1, 1))) then
      call report_problem("pstar", "pstar must be set in core_environment,"// &
                          " to derive the altitude and other fields.")
    endif
    if(is_missing(env%p_theta_levels(1, 1, 1))) then
      call report_problem("p_theta_levels", "p_theta_levels must be set "// &
                          "in core_environment, to derive the altitude, "// &
                          "exner and other fields.")
    endif

    ! UKCA sets these flags from l_chem_environ_gas_scalars, for the gases
    ! that are constant species in the chemistry scheme
    call ukca_get_config(l_chem_environ_co2_scalar=l_need_co2, &
                         l_chem_environ_n2_scalar=l_need_n2, &
                         l_chem_environ_o2_scalar=l_need_o2, &
                         l_chem_environ_ch4_scalar=l_need_ch4, &
                         l_chem_environ_h2_scalar=l_need_h2)
    call check_gas(l_need_co2, env%atmospheric_co2, "atmospheric_co2", "CO2")
    call check_gas(l_need_n2, env%atmospheric_n2, "atmospheric_n2", "N2")
    call check_gas(l_need_o2, env%atmospheric_o2, "atmospheric_o2", "O2")
    call check_gas(l_need_ch4, env%atmospheric_ch4, "atmospheric_ch4", "CH4")
    call check_gas(l_need_h2, env%atmospheric_h2, "atmospheric_h2", "H2")

    ! surf_albedo is only used by online Fast-JX photolysis
    if(cfg%i_photol_scheme == photol_fastjx .and. &
       .not. cfg%l_offline_photol) then
      if(any(is_missing(env%surf_albedo))) then
        call report_problem("surf_albedo", "surf_albedo is required for "// &
                            "online Fast-JX photolysis (i_photol_scheme "// &
                            "is Fast-JX and l_offline_photol = .false.). "// &
                            "It is not derived by the box; set it in "// &
                            "photolysis_environment.")
      endif
    endif

    if(n_problems > 0) then
      err_message = "Environment namelist inputs not set: "// &
                    trim(problem_names)//". See the warnings above for "// &
                    "why each is needed and how to fix it."
      err_code = box_errcode_env_missing
      call ereport(routine_name, err_code, err_message)
    endif

  contains

    subroutine check_gas(l_needed, value, field_name, species)

      !! Report a problem if UKCA needs a gas as an environment scalar but it
      !! has not been set

      !> True if UKCA needs the gas as an environment scalar
      logical, intent(in) :: l_needed
      !> The value read from the environment namelist
      real, intent(in) :: value
      !> Name of the environment field
      character(len=*), intent(in) :: field_name
      !> Name of the chemical species
      character(len=*), intent(in) :: species

      if(l_needed .and. is_missing(value)) then
        call report_problem(field_name, field_name//" is required "// &
                            "because l_chem_environ_gas_scalars = .true. "// &
                            "and "//species//" is a constant species in "// &
                            "this chemistry scheme. Set it in "// &
                            "prescribed_conc_environment, or set "// &
                            "l_chem_environ_gas_scalars = .false. to use "// &
                            "UKCA's built-in value.")
      endif

    endsubroutine check_gas

    subroutine report_problem(field_name, message)

      !! Warn about one problem field and add it to the list of problems

      !> Name of the environment field
      character(len=*), intent(in) :: field_name
      !> Why the field is needed and how to fix it
      character(len=*), intent(in) :: message
      !> Error code for the warning, as ereport may change its argument
      integer :: warn_code

      n_problems = n_problems + 1
      ! assignment truncates the list if there are very many fields
      if(n_problems == 1) then
        problem_names = field_name
      else
        problem_names = trim(problem_names)//", "//field_name
      endif
      warn_code = -box_errcode_env_missing
      call ereport(routine_name, warn_code, message)

    endsubroutine report_problem

  endsubroutine validate_environment_inputs

  subroutine validate_environment(cfg)

    !! Check that every environment field UKCA requires has been set. This
    !! checks the fields as held inside UKCA, so must be called after
    !! set_box_environment. All unset fields are collected and reported in
    !! one fatal error. Logical fields have no missing value, so are not
    !! checked.

    use ukca_api_mod, only: ukca_get_environment_varlist, &
                            ukca_maxlen_fieldname, ukca_maxlen_procname
    use ukca_environment_fields_mod, only: environ_field_ptrs, &
                                           environ_field_info
    use ukca_missing_data_mod, only: imdi
    use box_config_mod, only: box_config_type
    use box_environment_mod, only: is_missing
    use box_err_codes_mod, only: box_errcode_env_missing

    !> The box configuration
    type(box_config_type), intent(in) :: cfg
    !> Names of the environment fields UKCA requires
    character(len=ukca_maxlen_fieldname), pointer :: varnames_ptrs(:)
    !> Comma separated names of the required fields that are not set
    character(len=ukca_maxlen_message) :: missing_names
    !> Number of required fields that are not set
    integer :: n_missing
    !> True if the current field is not set
    logical :: missing
    !> Loop index over the fields
    integer :: i
    !> Error code for error reporting
    integer :: err_code
    !> Error message for error reporting
    character(len=ukca_maxlen_message) :: err_message
    !> Name of the routine for error reporting
    character(len=ukca_maxlen_procname) :: error_routine

    call ukca_get_environment_varlist(varnames_ptrs, err_code, &
                                      err_message, error_routine)
    if(err_code /= 0) then
      call ereport(error_routine, err_code, err_message)
    endif

    missing_names = ""
    n_missing = 0
    do i = 1, size(varnames_ptrs)
      ! the group numbers match those in print_ukca_environment
      select case(environ_field_info(i)%group)
      case(1)
        missing = .not. associated(environ_field_ptrs(i)%value_0d_real)
        if(.not. missing) then
          missing = is_missing(environ_field_ptrs(i)%value_0d_real)
        endif
      case(2)
        missing = .not. associated(environ_field_ptrs(i)%value_2d_integer)
        if(.not. missing) then
          missing = any(environ_field_ptrs(i)%value_2d_integer == imdi)
        endif
      case(3, 12, 14)
        missing = .not. associated(environ_field_ptrs(i)%value_2d_real)
        if(.not. missing) then
          missing = any(is_missing(environ_field_ptrs(i)%value_2d_real))
        endif
      case(5, 6, 7, 8, 9, 10)
        missing = .not. associated(environ_field_ptrs(i)%value_3d_real)
        if(.not. missing) then
          missing = any(is_missing(environ_field_ptrs(i)%value_3d_real))
        endif
      case(11)
        missing = .not. associated(environ_field_ptrs(i)%value_1d_real)
        if(.not. missing) then
          missing = any(is_missing(environ_field_ptrs(i)%value_1d_real))
        endif
      case(15)
        missing = .not. associated(environ_field_ptrs(i)%value_4d_real)
        if(.not. missing) then
          missing = any(is_missing(environ_field_ptrs(i)%value_4d_real))
        endif
      case default
        ! logical fields (groups 4 and 13) cannot be checked
        missing = .false.
      endselect

      ! UKCA requires surf_albedo for Fast-JX, but it is unused when the
      ! j-rates are read from the offline file
      if(cfg%l_offline_photol .and. &
         trim(varnames_ptrs(i)) == "surf_albedo") then
        missing = .false.
      endif

      if(missing) then
        n_missing = n_missing + 1
        ! assignment truncates the list if there are very many fields
        if(n_missing == 1) then
          missing_names = trim(varnames_ptrs(i))
        else
          missing_names = trim(missing_names)//", "//trim(varnames_ptrs(i))
        endif
      endif
    enddo

    if(n_missing > 0) then
      err_message = "Required environment fields not set: "// &
                    trim(missing_names)//". Set them in the environment "// &
                    "namelist, or change the config switch that requires "// &
                    "them (e.g. l_chem_environ_gas_scalars for "// &
                    "atmospheric_*)."
      err_code = box_errcode_env_missing
      call ereport(mod_name//":validate_environment", err_code, err_message)
    endif

  endsubroutine validate_environment

  subroutine check_int_in_range(value, value_name, min_val, max_val)

    !! Check if an integer value is within a specified range. If the value is
    !! out of range, an error is reported.

    !> The integer value to check
    integer, intent(in) :: value
    !> The name of the value for error reporting
    character(len=*), intent(in) :: value_name
    !> The minimum valid value
    integer, intent(in) :: min_val
    !> The maximum valid value
    integer, intent(in) :: max_val
    !> Logical indicating if the value is valid
    logical :: is_valid
    !> Error code for error reporting
    integer :: err_code
    !> Error message for error reporting
    character(len=ukca_maxlen_message) :: err_message
    !> Name of the routine for error reporting
    character(len=*), parameter :: routine_name = &
                                   mod_name//":check_int_in_range"

    is_valid = (value >= min_val .and. value <= max_val)

    if(.not. is_valid) then
      write(err_message, "(3A,I0,A,I0,3A,I0)") "Value of ", &
        trim(value_name), " (", value, ") is out of range: ", min_val, &
        " <= ", trim(value_name), " <= ", max_val
      err_code = box_errcode_config_range
      call ereport(routine_name, err_code, err_message)
    endif

  endsubroutine check_int_in_range

endmodule box_config_validator_mod
