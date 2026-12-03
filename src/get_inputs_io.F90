module get_inputs_io_mod

  !! Module for writing the list of inputs the UKCA box model needs for a given
  !! box config: the tracers, the non-transported prognostics (NTPs) and the
  !! environment fields, with the UKCA group each environment field is in.

  use ukca_api_mod, only: ukca_maxlen_fieldname, ukca_maxlen_message
  use umprintmgr, only: umMessage, umPrint
  use ereport_mod, only: ereport

  implicit none

  private

  public :: write_required_inputs

  !> Module name for error reporting
  character(len=*), parameter :: mod_name = "get_inputs_io_mod"

contains

  subroutine write_required_inputs(filename, namelist_path)

    !! Write the required inputs to a csv file, one row per input, with the
    !! columns index, type, name and group. The index counts from 1 within
    !! each type, in UKCA's order. The group is only set for environment
    !! fields. Call this after get_tracer_varnames, get_ntp_varnames and
    !! get_envgroup_varnames.

    use box_tracer_mod, only: tracer_varnames
    use box_ntp_mod, only: ntp_varnames
    use box_environment_mod, only: env_varnames, env_groups
    use box_err_codes_mod, only: box_errcode_io_get_inputs

    !> The name of the output file to write the required inputs to
    character(len=*), intent(in) :: filename
    !> Path to the box config namelist the inputs were worked out from
    character(len=*), intent(in) :: namelist_path

    !> The I/O status code returned by the open statement
    integer :: iostat
    !> Loop index
    integer :: i
    !> Error code for reporting I/O errors with the required inputs file
    integer :: err_code
    !> I/O unit number for the output file
    integer :: unit
    !> Message for error reporting
    character(len=ukca_maxlen_message) :: error_message
    !> Date from the date_and_time intrinsic, as ccyymmdd
    character(len=8) :: date
    !> Time from the date_and_time intrinsic, as hhmmss.sss
    character(len=10) :: time
    !> Routine name for error reporting
    character(len=*), parameter :: routine_name = "write_required_inputs"

    err_code = 0

    write(umMessage, '(2A)') 'Writing required inputs to file: ', &
      trim(filename)
    call umPrint(umMessage, src=mod_name//":"//routine_name)

    open(newunit=unit, file=filename, status='replace', action='write', &
         iostat=iostat)

    if(iostat /= 0) then
      write(error_message, '(2A)') 'Error opening file: ', &
        trim(adjustl(filename))
      err_code = box_errcode_io_get_inputs
      call ereport(mod_name//":"//routine_name, err_code, &
                   trim(error_message))
    endif

    call date_and_time(date=date, time=time)

    ! Comment lines saying where the file came from
    write(unit, '(A)') '# Required inputs for the UKCA box model'
    write(unit, '(A)') '# Written by: ukca_get_inputs'
    write(unit, '(2A)') '# Box config namelist: ', trim(namelist_path)
    write(unit, '(12A)') '# Written at: ', date(1:4), '-', date(5:6), '-', &
      date(7:8), 'T', time(1:2), ':', time(3:4), ':', time(5:6)

    write(unit, '(A)') 'index,type,name,group'

    call write_list(unit, 'tracer', tracer_varnames, 'fullht_real')
    call write_list(unit, 'ntp', ntp_varnames, 'fullht_real')

    ! env_varnames is in UKCA's group order, so the index runs straight
    ! through all the environment groups
    do i = 1, size(env_varnames)
      write(unit, '(I0,6A)') i, ',', 'env', ',', trim(env_varnames(i)), ',', &
        trim(env_groups(i))
    enddo

    close(unit)

    write(umMessage, '(A,3(I0,A))') 'Required inputs: ', &
      size(tracer_varnames), ' tracers, ', size(ntp_varnames), ' ntps, ', &
      size(env_varnames), ' environment fields'
    call umPrint(umMessage, src=mod_name//":"//routine_name)

  endsubroutine write_required_inputs

  subroutine write_list(unit, type_name, names, group)

    !! Write one csv row per name, with an empty group column.

    !> I/O unit number of the open output file
    integer, intent(in) :: unit
    !> The type of input, written in the type column
    character(len=*), intent(in) :: type_name
    !> The names of the inputs of this type, in UKCA's order
    character(len=ukca_maxlen_fieldname), intent(in) :: names(:)
    !> The group the whole list belongs to
    character(len=*), intent(in) :: group

    !> Loop index
    integer :: i

    do i = 1, size(names)
      write(unit, '(I0,6A)') i, ',', type_name, ',', trim(names(i)), ',', &
        trim(group)
    enddo

  endsubroutine write_list

endmodule get_inputs_io_mod
