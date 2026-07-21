class Person
  def initialize(date_of_birth)
    @date_of_birth = date_of_birth
  end

  def age_in_seconds
    Time.now - @date_of_birth
  end
end
