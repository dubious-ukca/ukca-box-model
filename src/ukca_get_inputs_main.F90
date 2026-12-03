program ukca_get_inputs_main

  !! Program to get required inputs for UKCA box model based upon the supplied
  !! namelist files.

  use box_debug_mod, only: set_debug_level
  use box_err_codes_mod, only: box_errcode_command_line
  use ereport_mod, only: ereport
  use ukca_api_mod, only: ukca_maxlen_message
  use umprintmgr, only: umMessage, umPrint
  use get_inputs_shell_mod, only: get_inputs_shell

  implicit none

  !> Program name for logging and error reporting
  character(len=*), parameter :: prog_name = "ukca_get_inputs_main"

  !> One command line argument
  character(len=256) :: arg
  !> Path to the box config namelist
  character(len=256) :: namelist_path
  !> Number of command line arguments
  integer :: num_args
  !> Index of the current command line argument
  integer :: i
  !> Debug level set by --debug
  integer :: debug_level
  !> Path to the output file for the required inputs
  character(len=256) :: output_file
  !> I/O status from reading the debug level
  integer :: iostat
  !> Whether the namelist file exists
  logical :: exists
  !> Error code for error reporting
  integer :: err_code
  !> Message for error reporting
  character(len=ukca_maxlen_message) :: err_msg

  ! Intrinsic function to get the number of command line arguments
  num_args = command_argument_count()

  ! code will fail if no namelist file is provided
  namelist_path = ''
  ! default optional inputs
  debug_level = 0
  output_file = 'required_inputs.csv'

  i = 1
  do while(i <= num_args)
    call get_command_argument(i, arg)

    select case(trim(arg))
    case('--help', '-h')
      call print_usage()
      stop 0

    case('--debug', '-d')
      call next_argument(i, arg)
      read(arg, *, iostat=iostat) debug_level
      if(iostat /= 0) then
        write(err_msg, "(2A)") "Invalid debug level: ", trim(arg)
        call report_usage_error(err_msg)
      endif

    case('--output', '-o')
      call next_argument(i, arg)
      read(arg, *, iostat=iostat) output_file
      if(iostat /= 0) then
        write(err_msg, "(2A)") "Invalid output file: ", trim(arg)
        call report_usage_error(err_msg)
      endif

    case default
      if(arg(1:1) == '-') then
        write(err_msg, "(2A)") "Unknown option: ", trim(arg)
        call report_usage_error(err_msg)
      endif

      if(len_trim(namelist_path) > 0) then
        write(err_msg, "(3A)") "Only one namelist file can be given, got '", &
          trim(arg), "' as well"
        call report_usage_error(err_msg)
      endif
      namelist_path = arg
    endselect

    i = i + 1
  enddo

  if(len_trim(namelist_path) == 0) then
    write(err_msg, "(A)") "No namelist file given"
    call report_usage_error(err_msg)
  endif

  inquire(file=trim(namelist_path), exist=exists)
  if(.not. exists) then
    write(err_msg, "(2A)") "Namelist file not found: ", trim(namelist_path)
    call report_usage_error(err_msg)
  endif

  ! Set the global debug level
  call set_debug_level(debug_level)

  call umPrint("Starting UKCA GET INPUTS", src=prog_name)
  write(umMessage, "(2A)") "Reading namelist from: ", trim(namelist_path)
  call umPrint(umMessage, src=prog_name)

  if(debug_level > 0) then
    write(umMessage, "(A, I0)") "Debug level set to: ", debug_level
    call umPrint(umMessage, src=prog_name)
  endif

  call get_inputs_shell(trim(namelist_path), output_file)

  call umPrint("Finished UKCA GET INPUTS", src=prog_name)

contains

  subroutine next_argument(index, value)

    !! Advance past an option and read its value, stopping with an error if
    !! the option is the last argument.

    !> Index of the option; on return, the index of its value
    integer, intent(inout) :: index
    !> The option's value
    character(len=256), intent(out) :: value
    !> The option itself, for the error message
    character(len=256) :: option

    call get_command_argument(index, option)
    if(index == command_argument_count()) then
      write(err_msg, "(2A)") trim(option), " option requires a value"
      call report_usage_error(err_msg)
    endif

    index = index + 1
    call get_command_argument(index, value)

  endsubroutine next_argument

  subroutine report_usage_error(message)

    !! Print the command line usage, then stop with an error.

    !> The error message
    character(len=*), intent(in) :: message

    call print_usage()
    err_code = box_errcode_command_line
    call ereport(prog_name, err_code, message)

  endsubroutine report_usage_error

  subroutine print_usage()

    !! Print the command line usage.
    call umPrint("Usage: ukca_get_inputs <namelist_file> " // &
      "[--debug <level>] [--output <file>]", src=prog_name)
    call umPrint("The namelist's IO section names the other input files; "// &
                 "relative paths are relative to the namelist's folder.", &
                 src=prog_name)
    call umPrint("Debug levels: 0=off, 1=info, 2=detailed, 3=verbose", &
                 src=prog_name)
    call umPrint("Output file for required inputs: " // trim(output_file), &
                 src=prog_name)

  endsubroutine print_usage


end program ukca_get_inputs_main